// Command rustfs-sites converges the private site buckets, IAM policies,
// parent users and service accounts declared by cadance.rustfsSites.
package main

import (
	"bytes"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"maps"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"sort"
	"strings"
	"time"
)

const (
	awsRegion   = "us-east-1"
	awsService  = "s3"
	adminPrefix = "/rustfs/admin/v3"
	probePrefix = ".rustfs-sites-check/"
)

type statement struct {
	Effect   string   `json:"Effect"`
	Action   []string `json:"Action"`
	Resource []string `json:"Resource"`
}

type policyDocument struct {
	Version   string      `json:"Version"`
	Statement []statement `json:"Statement"`
}

type keyPlan struct {
	Parent      string         `json:"parent"`
	CheckBucket string         `json:"checkBucket"`
	Scope       policyDocument `json:"scope"`
}

type plan struct {
	Owner   string                    `json:"owner"`
	Buckets []string                  `json:"buckets"`
	Parents map[string]policyDocument `json:"parents"`
	Keys    map[string]keyPlan        `json:"keys"`
}

type addUserRequest struct {
	SecretKey string `json:"secretKey"`
	Status    string `json:"status"`
}

type serviceAccount struct {
	ParentUser    string `json:"parentUser"`
	Name          string `json:"name"`
	ImpliedPolicy *bool  `json:"impliedPolicy"`
}

func (s serviceAccount) managedBy(parent, owner string) bool {
	return s.ParentUser == parent && s.Name == owner && s.ImpliedPolicy != nil && !*s.ImpliedPolicy
}

type plannedAccount struct {
	keyPlan
	key      string
	secret   string
	existing bool
}

type createServiceAccountRequest struct {
	Policy     string  `json:"policy"`
	Expiration *string `json:"expiration"`
	Name       string  `json:"name"`
	AccessKey  string  `json:"accessKey"`
	SecretKey  string  `json:"secretKey"`
	TargetUser string  `json:"targetUser"`
}

type updateServiceAccountRequest struct {
	NewPolicy    string `json:"newPolicy"`
	NewSecretKey string `json:"newSecretKey"`
}

func main() {
	if err := run(); err != nil {
		slog.Error("provisioning failed", "error", err)
		os.Exit(1)
	}
}

func run() error {
	if len(os.Args) != 2 {
		return errors.New("usage: rustfs-sites <plan>")
	}
	p, err := loadPlan(os.Args[1])
	if err != nil {
		return err
	}
	accessKey := os.Getenv("RUSTFS_ACCESS_KEY")
	secretKey := os.Getenv("RUSTFS_SECRET_KEY")
	if accessKey == "" || secretKey == "" {
		return errors.New("RUSTFS_ACCESS_KEY and RUSTFS_SECRET_KEY must be set")
	}
	addr := os.Getenv("SITES_ADDRESS")
	if err := requireLoopback(addr); err != nil {
		return err
	}

	admin := newAPI(addr, accessKey, secretKey)
	accounts, err := prepareServiceAccounts(admin, p)
	if err != nil {
		return err
	}
	if err := ensureBuckets(admin, p); err != nil {
		return err
	}
	if err := ensureUsers(admin, p); err != nil {
		return err
	}
	if err := ensureServiceAccounts(admin, p.Owner, accounts); err != nil {
		return err
	}
	// A removed site's key still exists. Even rewriting an already attached
	// policy can restore access, so wait until all key updates have succeeded.
	if err := ensureParentPolicies(admin, p); err != nil {
		return err
	}
	if err := probeServiceAccounts(addr, accounts); err != nil {
		return err
	}
	slog.Info("converged", "buckets", len(p.Buckets), "keys", len(p.Keys))
	return nil
}

func loadPlan(path string) (*plan, error) {
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, fmt.Errorf("reading plan: %w", err)
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.DisallowUnknownFields()
	var p plan
	if err := dec.Decode(&p); err != nil {
		return nil, fmt.Errorf("decoding plan: %w", err)
	}
	if p.Owner == "" {
		return nil, errors.New("plan has no owner")
	}
	for key, spec := range p.Keys {
		if _, ok := p.Parents[spec.Parent]; !ok {
			return nil, fmt.Errorf("key %q names unknown parent %q", key, spec.Parent)
		}
		if spec.CheckBucket == "" {
			return nil, fmt.Errorf("key %q has no check bucket", key)
		}
	}
	return &p, nil
}

func requireLoopback(addr string) error {
	host, _, err := net.SplitHostPort(addr)
	if err != nil {
		return fmt.Errorf("expected 127.0.0.1:port: %w", err)
	}
	ip, err := netip.ParseAddr(host)
	if err != nil || !ip.IsLoopback() {
		return errors.New("expected 127.0.0.1:port")
	}
	return nil
}

func ensureBuckets(a *api, p *plan) error {
	for _, bucket := range p.Buckets {
		status, resp, err := a.do(http.MethodPut, "/"+bucket, nil, nil)
		if err != nil {
			return fmt.Errorf("create bucket %s: %w", bucket, err)
		}
		if status < 200 || status > 299 {
			return fmt.Errorf("create bucket %s: HTTP %d: %s", bucket, status, snippet(resp))
		}
		status, resp, err = a.do(http.MethodGet, "/"+bucket, url.Values{"policy": {""}}, nil)
		if err != nil {
			return fmt.Errorf("read bucket policy %s: %w", bucket, err)
		}
		if status == http.StatusNotFound && bytes.Contains(resp, []byte("NoSuchBucketPolicy")) {
			continue
		}
		if status >= 200 && status <= 299 {
			return fmt.Errorf("Review existing bucket policy on %s", bucket)
		}
		return fmt.Errorf("read bucket policy %s: HTTP %d: %s", bucket, status, snippet(resp))
	}
	return nil
}

func ensureUsers(a *api, p *plan) error {
	for _, user := range slices.Sorted(maps.Keys(p.Parents)) {
		password, err := randomSecret()
		if err != nil {
			return err
		}
		body, err := json.Marshal(addUserRequest{SecretKey: password, Status: "enabled"})
		if err != nil {
			return fmt.Errorf("encoding user %s: %w", user, err)
		}
		if _, err := a.adminCall(http.MethodPut, "/add-user", url.Values{"accessKey": {user}}, body); err != nil {
			return fmt.Errorf("user %s: %w", user, err)
		}
	}
	return nil
}

func ensureParentPolicies(a *api, p *plan) error {
	for _, user := range slices.Sorted(maps.Keys(p.Parents)) {
		doc, err := json.Marshal(p.Parents[user])
		if err != nil {
			return fmt.Errorf("encoding policy for %s: %w", user, err)
		}
		name := p.Owner + "-" + user
		if _, err := a.adminCall(http.MethodPut, "/add-canned-policy", url.Values{"name": {name}}, doc); err != nil {
			return fmt.Errorf("policy %s: %w", name, err)
		}
		attach := url.Values{"policyName": {name}, "userOrGroup": {user}, "isGroup": {"false"}}
		if _, err := a.adminCall(http.MethodPut, "/set-user-or-group-policy", attach, nil); err != nil {
			return fmt.Errorf("attaching policy %s: %w", name, err)
		}
	}
	return nil
}

func checkUnmanagedAccounts(a *api, user, owner string) error {
	body, err := a.adminCall(http.MethodGet, "/list-service-accounts", url.Values{"user": {user}}, nil)
	if err != nil {
		return fmt.Errorf("listing service accounts for %s: %w", user, err)
	}
	var list struct {
		Accounts []serviceAccount `json:"accounts"`
	}
	if err := json.Unmarshal(body, &list); err != nil {
		return fmt.Errorf("decoding service accounts for %s: %w", user, err)
	}
	if list.Accounts == nil {
		return fmt.Errorf("missing service account list for %s", user)
	}
	for _, account := range list.Accounts {
		if !account.managedBy(user, owner) {
			return fmt.Errorf("Unexpected or unrestricted service account under %s", user)
		}
	}
	return nil
}

// Inspect all children, including retired ones, before changing any IAM state.
// A key owned by another parent will not appear in our parents' lists.
func prepareServiceAccounts(a *api, p *plan) ([]plannedAccount, error) {
	for _, user := range slices.Sorted(maps.Keys(p.Parents)) {
		if err := checkUnmanagedAccounts(a, user, p.Owner); err != nil {
			return nil, err
		}
	}
	accounts := make([]plannedAccount, 0, len(p.Keys))
	for _, key := range slices.Sorted(maps.Keys(p.Keys)) {
		secret, err := readSecret(key)
		if err != nil {
			return nil, err
		}
		account := plannedAccount{keyPlan: p.Keys[key], key: key, secret: secret}
		status, body, err := a.do(http.MethodGet, adminPrefix+"/info-service-account", url.Values{"accessKey": {key}}, nil)
		if err != nil {
			return nil, fmt.Errorf("inspect service account %s: %w", key, err)
		}
		switch status {
		case http.StatusNotFound:
			// Create only. A concurrent create must never turn into an update.
		case http.StatusOK:
			var current serviceAccount
			if err := json.Unmarshal(body, &current); err != nil {
				return nil, fmt.Errorf("decode service account %s: %w", key, err)
			}
			if !current.managedBy(account.Parent, p.Owner) {
				return nil, fmt.Errorf("refusing to replace service account %s: expected a scoped %s key under %s", key, p.Owner, account.Parent)
			}
			account.existing = true
		default:
			return nil, fmt.Errorf("inspect service account %s: HTTP %d", key, status)
		}
		accounts = append(accounts, account)
	}
	return accounts, nil
}

func ensureServiceAccounts(a *api, owner string, accounts []plannedAccount) error {
	for _, account := range accounts {
		scope, err := json.Marshal(account.Scope)
		if err != nil {
			return fmt.Errorf("encoding scope for %s: %w", account.key, err)
		}
		var request any
		var query url.Values
		method, path := http.MethodPut, "/add-service-account"
		if account.existing {
			method, path = http.MethodPost, "/update-service-account"
			query = url.Values{"accessKey": {account.key}}
			request = updateServiceAccountRequest{NewPolicy: string(scope), NewSecretKey: account.secret}
		} else {
			request = createServiceAccountRequest{
				Policy:     string(scope),
				Name:       owner,
				AccessKey:  account.key,
				SecretKey:  account.secret,
				TargetUser: account.Parent,
			}
		}
		body, err := json.Marshal(request)
		if err != nil {
			return fmt.Errorf("encoding service account %s: %w", account.key, err)
		}
		if _, err := a.adminCall(method, path, query, body); err != nil {
			return fmt.Errorf("service account %s: %w", account.key, err)
		}
	}
	return nil
}

func probeServiceAccounts(addr string, accounts []plannedAccount) error {
	for _, account := range accounts {
		client := newAPI(addr, account.key, account.secret)
		query := url.Values{"list-type": {"2"}, "prefix": {probePrefix}}
		status, resp, err := client.do(http.MethodGet, "/"+account.CheckBucket, query, nil)
		if err != nil {
			return fmt.Errorf("credential check %s: %w", account.key, err)
		}
		if status < 200 || status > 299 {
			return fmt.Errorf("Credential check failed for %s: HTTP %d: %s", account.key, status, snippet(resp))
		}
	}
	return nil
}

func readSecret(key string) (string, error) {
	dir := os.Getenv("CREDENTIALS_DIRECTORY")
	if dir == "" {
		return "", errors.New("CREDENTIALS_DIRECTORY is not set")
	}
	raw, err := os.ReadFile(filepath.Join(dir, key))
	if err != nil {
		return "", fmt.Errorf("reading secret for %s: %w", key, err)
	}
	secret := strings.TrimSpace(string(raw))
	if secret == "" {
		return "", fmt.Errorf("secret for %s is empty", key)
	}
	return secret, nil
}

func randomSecret() (string, error) {
	buf := make([]byte, 20)
	if _, err := rand.Read(buf); err != nil {
		return "", fmt.Errorf("generating secret: %w", err)
	}
	return hex.EncodeToString(buf), nil
}

func snippet(body []byte) string {
	text := strings.Join(strings.Fields(string(body)), " ")
	if len(text) > 200 {
		text = text[:200]
	}
	return text
}

type api struct {
	http      *http.Client
	host      string
	accessKey string
	secretKey string
	now       func() time.Time
}

func newAPI(host, accessKey, secretKey string) *api {
	return &api{
		http:      &http.Client{Timeout: 30 * time.Second},
		host:      host,
		accessKey: accessKey,
		secretKey: secretKey,
		now:       time.Now,
	}
}

// adminCall sends an admin API request and treats any non-2xx status as an error.
func (a *api) adminCall(method, path string, query url.Values, body []byte) ([]byte, error) {
	status, resp, err := a.do(method, adminPrefix+path, query, body)
	if err != nil {
		return nil, fmt.Errorf("%s %s: %w", method, path, err)
	}
	if status < 200 || status > 299 {
		return nil, fmt.Errorf("%s %s: HTTP %d: %s", method, path, status, snippet(resp))
	}
	return resp, nil
}

// do sends a signed request and returns the response for the caller to judge.
func (a *api) do(method, path string, query url.Values, body []byte) (int, []byte, error) {
	u := &url.URL{Scheme: "http", Host: a.host, Path: path, RawQuery: canonicalQuery(query)}
	req, err := http.NewRequest(method, u.String(), bytes.NewReader(body))
	if err != nil {
		return 0, nil, err
	}
	now := a.now().UTC()
	amzDate := now.Format("20060102T150405Z")
	dateStamp := now.Format("20060102")
	payloadHash := sha256Hex(body)
	req.Header.Set("X-Amz-Date", amzDate)
	req.Header.Set("X-Amz-Content-Sha256", payloadHash)
	if len(body) > 0 {
		req.Header.Set("Content-Type", "application/json")
	}

	names := []string{"host", "x-amz-date", "x-amz-content-sha256"}
	if len(body) > 0 {
		names = append(names, "content-type")
	}
	sort.Strings(names)
	var canonicalHeaders strings.Builder
	for _, name := range names {
		value := a.host
		if name != "host" {
			value = req.Header.Get(name)
		}
		canonicalHeaders.WriteString(name + ":" + strings.TrimSpace(value) + "\n")
	}
	signedHeaders := strings.Join(names, ";")
	canonicalRequest := strings.Join([]string{
		method,
		u.EscapedPath(),
		canonicalQuery(query),
		canonicalHeaders.String(),
		signedHeaders,
		payloadHash,
	}, "\n")
	scope := dateStamp + "/" + awsRegion + "/" + awsService + "/aws4_request"
	stringToSign := "AWS4-HMAC-SHA256\n" + amzDate + "\n" + scope + "\n" + sha256Hex([]byte(canonicalRequest))
	key := hmacSHA256([]byte("AWS4"+a.secretKey), dateStamp)
	key = hmacSHA256(key, awsRegion)
	key = hmacSHA256(key, awsService)
	key = hmacSHA256(key, "aws4_request")
	signature := hex.EncodeToString(hmacSHA256(key, stringToSign))
	req.Header.Set("Authorization", fmt.Sprintf("AWS4-HMAC-SHA256 Credential=%s/%s, SignedHeaders=%s, Signature=%s",
		a.accessKey, scope, signedHeaders, signature))

	res, err := a.http.Do(req)
	if err != nil {
		return 0, nil, err
	}
	defer res.Body.Close()
	data, err := io.ReadAll(io.LimitReader(res.Body, 1<<20))
	if err != nil {
		return 0, nil, err
	}
	return res.StatusCode, data, nil
}

func canonicalQuery(query url.Values) string {
	if len(query) == 0 {
		return ""
	}
	var parts []string
	for _, name := range slices.Sorted(maps.Keys(query)) {
		values := slices.Clone(query[name])
		sort.Strings(values)
		for _, value := range values {
			parts = append(parts, awsEncode(name)+"="+awsEncode(value))
		}
	}
	return strings.Join(parts, "&")
}

func awsEncode(s string) string {
	var b strings.Builder
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c >= 'A' && c <= 'Z', c >= 'a' && c <= 'z', c >= '0' && c <= '9', c == '-', c == '_', c == '.', c == '~':
			b.WriteByte(c)
		default:
			fmt.Fprintf(&b, "%%%02X", c)
		}
	}
	return b.String()
}

func sha256Hex(data []byte) string {
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:])
}

func hmacSHA256(key []byte, data string) []byte {
	mac := hmac.New(sha256.New, key)
	mac.Write([]byte(data))
	return mac.Sum(nil)
}
