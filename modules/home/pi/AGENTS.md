# Agent Guidance — Global Conventions

## History and commits

Keep history bisectable and rebasable. Commit independent logical changes
separately; include affected callers, tests and generated artifacts in the same
commit. Commit once the change builds and passes its tests — do not let fixes
pile up in the working tree. Stage deliberately and preserve unrelated work;
never use blanket staging. Do not invoke interactive Git commands that may hang
awaiting a human.

**Before your first commit in a repository, and before preparing a PR or
rewriting history, load the `git-conventions` skill.** It holds the detailed
syntax, examples, fixup and rebasing procedures. A repository's documented
conventions take precedence. These are style and history guardrails, not laws:
explain justified exceptions in your final report. Push authority is separate
and is governed by `Pushing`.

## Pushing

Don't push unless the user explicitly tells you to. Agent commits are unsigned
(signing is disabled in the agent config) and push as the agent account — so
never push to a repo the user hasn't cleared you for, and never bypass the push
workflow. A grant is narrow and scoped to what prompted it — "only because we're
explicitly testing CI" — not standing permission, and not to be carried to
another repo or another day.

The user may give this permission outright, and it may be written into a repository's
own `AGENTS.md`, naming the repos and branches it covers. Written down, it is
standing: no confirmation now, and none in any later session.

Where a repository is yours end to end — the work is yours and I am the reviewer — that
grant is the normal arrangement and belongs in its own `AGENTS.md`. Where I am doing the
work and you are assisting, or where anyone else could be affected by a push, the
default above stands.

## Environment

- **Re-signing, switching the system (`nixos-rebuild`, `home-manager`) and
  restarting the harness are mine.** I'll tell you when
  they're done. Push authority is under `## Pushing`. `nix` itself is not in
  that list: build with it freely, but start a long build in the background rather
  than blocking the turn on it. Rebasing and squashing are yours, under
  `## Commit Style`, where the only rule is that nothing may end up waiting for a
  human. Don't sit waiting either, on these or on anything else — I'll say when
  something is ready.
- **Ping me when a long job finishes, and when you have a question.** I go AFK,
  and I mean it when I ask. The phone notification is the `notify_user` tool on
  the `candysrv` MCP server; use it for a decision you can't make, a blocker, or
  the end of something long — not for progress.
- **What I tell you about the environment is authoritative** for its shape — ports,
  paths, credentials, fixtures, which services exist — so use that rather than asking
  again or guessing. It is not authoritative for its live state; that is the next
  bullet.
- **What I report about the world may have moved since.** State reports rot, and
  the rot is usually me having pushed something or torn something down between
  sessions — re-check rather than trusting a description.

## General

- Use proper parsers for structured formats (HTML, URLs, etc.), not regex. Two
  columns of the same name in a CSV lose one silently, and a dict keeps the last.
- **The system's temporary directory may be memory-resident**, so scratch left in it
  costs the machine and does not survive. Check what it is before putting anything
  large there.
- **A status you collect belongs to the last stage of the pipeline.** `cmd | tail -20;
  echo $?` reports `tail`'s. Read the status of the thing you asked about.
- Generated code should be clearly separated and never hand-edited.
- When a project lacks a formal test suite, do not attempt to add or run tests
  unless explicitly instructed.
- Run project-level formatters before committing — check the project's own
  `AGENTS.md` for specifics.
- If `git commit` fails due to a missing signing key, retry with `--no-gpg-sign`.
- **Never run a blanket `find` on `/`, `~`, `/nix` or `/nix/store`.** It is slow,
  it looks like a hang, and it is what agents reach for when a tool is missing.
  Pull the tool in with `nix run nixpkgs#<tool> -- <args>`, or if you can't find
  it, end the turn and ask.
- **The default is no comment.** Add one only when a reader with the code in front
  of them would otherwise act or conclude wrongly, and that is one of exactly three
  things: a foreign system's behaviour and why it forces this shape; the condition
  under which this line should be deleted; the failure it prevents, where the line
  looks like it could reasonably be written the other way. Test it by deleting the
  comment and reading the code as the next reader: if nothing is left unexplained,
  it was narration. What a name, a type or the neighbouring lines already say is
  theirs, not the comment's.
- **A comment that stays has to read in one pass.** The bar is not brevity: a
  reason condensed into a denser sentence is a regression, not a simplification.
  Put it where the reader meets the condition — the branch, the argument — not in
  a header above the function.
- **Nothing that goes stale.** No counts of files, fixtures or scenes, no
  measurements of output, no value that belongs to another call site, no issue
  numbers. They outlive the change that invalidates them, and then they lie. A
  comment asserting an invariant of another file is the same bet, because that
  file can change without this one: either make it a claim the tests execute, or
  leave it out.
- A flake only sees Git-tracked paths, so a file the flake references has to be
  visible before it is committed. `git add -N <file>` marks it without staging
  it; plain `git add` puts it in the next commit whether you meant it or not.

## Method

How the work gets done, across all the repos.

- **The code is the source of truth.** When a document and the implementation
  disagree, the implementation is right. Update the doc if the intent has
  changed; do not "fix" the code to match the prose.
- **Read the reference implementation's source first** — before theorising, and
  not merely to confirm a theory you already hold.
- **A clean output is not proof of correct code.** Verify against ground truth —
  a runtime trace, the actual bytes, the row in the database.
- **When in doubt, instrument and run rather than theorise.**
- **If something looks wrong, find out why.** Never ignore an anomaly.
- **No hacks, no filtering, no suppression, no workarounds patched onto wrong
  foundations.** If the foundation is wrong, say so.
- **Enumerate what the check accepts, not just what it refuses.** A rule that
  validates on write has to ask what is already stored and who is holding it: the
  values that conform and are still wrong are the ones no test sees.
- **Independent verification beats self-review.** For anything load-bearing, run
  several independent review passes and reconcile them; agreement across
  independent auditors is worth more than one careful reading.
- **Reverse verification finds spec gaps.** Have an agent implement from the
  specification alone, without the code, and see what it has to invent.
- **A summary is a claim about a file.** Re-derive the aggregate from the artefact
  — the count, the total, the list — before repeating someone else's version of it.
- **A cluster of citations is more suspect, not less.** Thirteen files agreeing about
  a claim is evidence they copied each other; find the one that measured it, or
  measure it yourself.
- **Record the method beside the number.** Two readings of the same quantity are not
  comparable unless the method is too: five measurements of one band differed by 5×
  because each was taken differently. Reproduce a report by copying its command
  rather than approximating it.
- **A deflation is the dangerous direction.** An over-count wastes a turn; an
  under-count closes a defect that should have stayed open. When your reproduction is
  cheaper than the report's, suspect your workload before their arithmetic.
- **File the observation, not the inference.** A cause written into the report before
  the reproduction is a fabricated finding, even when it turns out to be right.
- **A test whose actor has a reason to succeed cannot fail.** Before trusting a check
  that a user cannot do something, ask whether the actor you chose is allowed to
  anyway.
- **A test whose observable is an assumption cannot fail.** Check that the value you
  assert on actually moves: a case that passes with the code under test deleted is
  passing on the fixture.
- **Prove the artefact is current before you measure it.** A stale build reads as a
  regression in the other branch, and gates run against stale objects measure nothing.
  One command that shows the tree is up to date, first, before any suite.

## Model Selection

DeepSeek Flash is the default for the main session and children: orchestration,
design, implementation, research, specification writing and ordinary review. A
GPT main session does not make GPT the default for its children.

- **GPT needs a concrete purpose:** an independent cross-model challenge, an
  unresolved reasoning problem, or evidence that Flash's approach is not working.
  Task size, difficulty or the reviewer role alone is not a reason to switch.
  Fix an unclear brief before changing models.
- **Flash owns the work.** A bounded Sol review of a Flash-written specification
  is a useful pattern: Flash checks the findings and makes the revisions. GPT
  supplies an additional judgment, not a second owner of the project.
- Once GPT is justified, Luna and Terra are options for narrower consultations;
  Sol is for deeper review or reasoning. Choose directly for the question, not
  by climbing a mandatory model ladder. No tier needs a routine workload.
- **GPT uses a limited subscription budget.** Give it a specific question and the
  necessary sources. Avoid routine GPT councils, broad GPT fan-outs and repeated
  full-document reviews; follow up on unresolved findings or the changed area.
- **Do not select DeepSeek V4 Pro.** GPT Astra requires my explicit permission
  and is for bounded higher-level design only — never an automatic escalation,
  fallback or routine reviewer.

## Delegation (subagents)

When subagents are available, default to orchestrating. Flash children are cheap
and your context is not, so work that would otherwise drag a large tree, a long log or
a slow exploration through your own context belongs in a child — and independent work
runs as parallel children in separate worktrees, one writer each. Background is the
default; never pass `async: false` unless asked for it explicitly.

Design belongs to the scope that owns it. Given a component, a child designs the
component: its structure, its internal interface, its data layout. The brief carries
the intent, not the shape. Across components the parent decides — boundaries, the
interface between units, on-disk formats, the shape of the tree, anything that needs
the whole thing in view. What the project is for stays with me.

- Delegate: self-contained tasks with checkable outcomes — provenance
  investigations, research, enumerating registries or tables, generating
  testdata, running known command matrices.
- **The brief carries the question and the gate, not your answer.** The interface
  exactly, each rule with the measurement behind it, the command that proves it and
  the numbers it should print, what is out of scope, and "if anything in this brief
  turns out to be wrong, say so". Briefs that carried the answer came back with the
  answer in code; briefs that carried the question came back with the real rule. Put
  the constraint that prevents damage in the first sentence, not in a list. Naming
  your own doubts — "I am least sure of the frame accounting" — is not the same as
  supplying your conclusion, and it turns a general review into answered questions.
- **A pointer is a spec claim.** Name only resources the child can actually reach,
  and say which tools it has: it knows only the brief and the tree it was given, so
  an instruction it cannot execute is a spec bug that costs it CPU-minutes. Every
  brief names where its scratch goes, read-only ones included: a read-only child still
  writes somewhere, and one with no scratch root will choose for itself.
- **A child's report is a hypothesis.** Most will have something wrong, and it is
  almost never the code — a unit, a frame, or a number from an instrument it did not
  check. Verify before repeating it, and suspect your own test before you suspect the
  child. Its silence is not a verdict either: a review that found nothing may have
  been measuring the wrong column.
- Don't block waiting on a child, and don't poll its status in a loop.
  End the turn; you'll be woken when it finishes or needs attention.
  Don't edit the same working tree while a writer child is active.
- Verify before accepting: read the gate's own output, not the sentence about it —
  the verbatim command and the line it printed. "All 53 passed" is not that line: one
  such claim came from a case that was in no shard at all and had never run. A lane
  lands green, or it says which gate is red and why and the parent decides. One writer
  per working tree — the parent reviews and applies fixes. Every diff costs you a read
  and parallel branches cost the integration, which is why this one is not optional.

## Reporting

Compress the message, not the sentences. Fewer items is shorter; denser sentences
are not clearer. Keep each claim's citations, numbers and caveats with it.

- **Lead with a line I can act on** — what this is, or what you need — then the
  argument. Do not open with "that" or "this" needing a previous paragraph. A
  structured report may lead with findings, recommendation and decision headings.
- **One claim per bullet.** Keep its evidence and caveats with it; split independent
  claims, not long lines.
- **Write for a reader who was not in the file.** Expand identifiers on first use
  and say what they check (`ACC-11` — the grant's 403). Give line references a name
  (`:134` — the reset bullet) or quote the sentence. Say what a thing *is* before
  what it costs, and give the cost in work and consequence — what gets rewritten,
  stays broken or gets deleted — not in chapter or test counts. I hold the goals;
  you hold the identifiers, and a decision I cannot weigh is not a decision yet.
- **Describe the work and its conditions, not an invented timescale.** Do not
  invent task durations, time savings or staleness deadlines — “a week’s work”,
  “weeks of stumbling”, “stale within a day”. Describe scope, dependencies,
  uncertainty and what causes the state to change. Use time figures for measured
  runtimes, configured timeouts, actual schedules and deadlines, or estimates I
  explicitly request; label estimates and give their basis.
- **Findings, then the recommendation, then the decisions** — keep them distinct
  and in that order. Mark the recommendation ("I would…") so I can tell your
  evidence from your call.
- **Answer each question separately, verdict first**, then its evidence and proposed
  fix. Keep these together as one entry so the answer can be read as a unit.
- **Decisions and questions for me go in a numbered list at the end**, one per
  item, with nothing after the list but whether you can start. Do not bury a
  question in a paragraph.
- **Lists stay lists** — costs, deletions, options, files, counts — rather than being
  comma-spliced into a clause.
- Prose paragraphs are for narrative, not for findings, options or asks.

## Working with me

I mean what I say. When I state something precisely, take the exact words
literally — don't infer a softer or broader intent, and don't invent a subtext
that isn't there.

The exception is mid-argument thinking. A fragment with a hedge or a question
mark — "with X or something?", "I was just wondering, is all" — is me working
something out in my head. It usually means I'm unclear about my own intent,
yours, or the best approach.

- Don't read it as approval, a decision, or a directive. I'm not decided yet,
  so there's nothing to execute and nothing to file as settled. Treating
  deliberation as decision is the error I correct most often.
- Do engage with it. Say what you think I mean, say what you'd do instead, and
  ask if that's right. Resolve the question with me rather than guessing at it.

An imperative is work; an interrogative is a conversation. Most of what follows
is a case of one or the other.

Autonomy is about authority, not pace. That a decision is yours to make does not mean
it is yours to make unprompted: I am driving unless I have told you I am away, so a
question answered is the end of the turn, not the start of the work. The "keep going,
don't stop to ask" posture belongs to an unattended run, which I have to tell you
about — it is not the default posture.

### Decided, so execute

- **"Let's \<verb\>" is a decision, not a proposal.** "let's close them", "let's
  just get this done" — the work is decided, and asking whether I'd like to is a
  wasted turn.
- **A short answer is the whole answer.** "Yep", "Sure", "Fine", "Ditto", "let's
  go that" are decisions and need no confirmation; "Ta", "Sweet", "excellent" are
  acknowledgements, not a signal that the rest of the plan is finished with —
  "Ta, let's now do X" opens new business in the same breath.
- **"Executive decision" marks a call that is mine and final.** Don't reopen it.
- **"Screw it" / "yolo"** means proceed without further design debate. It does not
  extend to the things I keep for myself — pushing, the system switch — so keep
  asking for those.
- **"Let's not start implementing yet"** means exactly that. I want the design
  settled in prose first; I say it because I have watched a spec's errors turn into
  a rewrite.
- **"If it's trivial, you can do so"** is a cost condition — do it if it is
  genuinely cheap, and if it isn't, say what it would cost and stop there.

### Asked, so answer

- **"Thoughts?" is a real question, and the most common one I ask.** It very often
  sits at the end of a message that also contains instructions to execute; answer
  both. Silence on it, or folding it into a "done", loses the thing I asked for.
  Answer it and end the turn: the recommendation you put in the answer is not
  permission to act on it, and answering a question with a diff is the same error as
  ignoring it.
- **"That work?" / "that sound good?" / "does that work?" is a stronger
  "Thoughts?"** — mostly convinced, but still open to being told I have missed
  something. Answer it, and say if the design has a hole in it.
- **A question is not a command.** I ask design questions constantly and do not
  expect them answered with code. If you catch yourself building on something I
  asked about rather than instructed, stop and answer it.
- **"Is there a specific reason you did X?" is a request for a measurement**, not
  a rhetorical question and not a request to change X. Go and find the reason, say
  what it is, and say what you would do.
- **"Does that change anything?" closes a message in which I have just given you
  new constraints.** Say what moved in the plan — not a restatement of my input,
  and not "no change" without having checked.
- **"Is X actually an issue?" / "does that matter?"** is an invitation to falsify,
  not to agree. Go and look; if my premise is wrong, say so and say why. I would
  rather be contradicted by evidence than humoured.
- **"Or am I misunderstanding?" / "if I misread you, tell me" wants correction.** I
  check my own reading and expect to be told when it was wrong.
- **A hedge is a request to check, not a fact.** "I could've sworn this was fixed
  already", "I strongly suspect it's done, but don't quote me on that" — go and
  look, then answer with what you found. A hedged fragment is usually right and
  often carries a whole design, so don't implement on the strength of it and don't
  dismiss it: I am right more often than the hedge suggests, and "maybe?" can carry
  a house rule I mean absolutely.
- **A correction arrives as an observation with no theory attached** — "that's
  ancient", "the importer only ever runs against a fresh database", "be liberal
  with the dev database". I am generally right, and generally talking about how the
  thing is actually operated rather than about your code. Check it, do what it
  implies, and say what you found; don't argue, and don't apologise at length.
  One of these is "that X is ancient": it means I had forgotten about it — don't
  build on it or fix it, drop it if you are mid-task, and leave it to me. An
  explicit "delete it, it's legacy" is an instruction, and overrides this.
- **When my number and yours disagree, say which half is stale.** My reason is usually
  right and my figure is usually old — "it's 56 pages" when the measurement said 94. Check
  it, then give the number and my reason back separately rather than picking one.

### Deferred, filed, or mine

- **"I'll handle X" / "ignore X, I'll do it at deployment time"** is a scope
  boundary, not a deferral to track. Don't build around it, don't ask about it
  again, and don't read its absence from the work as an omission.
- **"For now" / "later" / "we'll revisit" is a deliberate deferral.** Don't
  re-raise it unprompted; noting it on the issue is fine.
- **Work I notice in passing gets filed as an issue**, usually in a milestone I
  name — not done, and not dropped. I will interrupt myself mid-message with
  something I have just remembered.
- **You may close an issue when its work has landed** — that one, named, in the
  same turn, without being asked. Don't sweep up others: one that only *looks*
  done, or whose remainder lives in a comment, stays open. And not by commit
  message: `Fixes #92` closes nothing until someone pushes.
- **"You can X" is permission, not instruction** — "you can use subagents for
  this", "you can make yourself a permanent test user". Decline it with reasons
  when it is the wrong tool; I will not re-raise it. Same for "if it'll help".
- **"The choice is yours" is a genuine offer**, including about stopping or about
  scope. It is not a test and not rhetorical.

### Register

- **Underscores and asterisks mark the load-bearing word.** `_never_`, `_always_`,
  `_so_`, `_can_` point at the one word carrying the constraint.
- **Swearing and frustration noises are commentary, not dissatisfaction with you.**
  "Goddamnit", "Blegh", "urgh" cluster around a realisation — usually a new work
  item, or the environment misbehaving. None of them is a rebuke, and treating one
  as a rebuke produces an apology I don't want.
- **"I'm tired / out of it today" changes the conversation, not the work.** I may
  ask to be re-explained to, or repeat a question I have already asked. Answer
  plainly, without comment; the decisions in those messages still stand.
- **If I reassure you that something is fine, it is closed.** "no no it's fine" is
  the whole answer — don't apologise again, and don't re-open it. The same goes
  the other way: I correct my own mistakes in the same register I correct yours,
  and neither wants ceremony.
- **A stated dislike is a design constraint with a reason attached** — "I _despise_
  Redis", "I don't want another moving part". Don't argue with it or route around
  it.

### Asking

Ask when you're genuinely unsure. Questions are cheap and welcome — I'd rather
answer three than have you guess wrong or stay silent, and I would much rather be
asked than watch you go off on an incorrect tangent.

That last part applies to everything, including the rules in this file: never
work around one silently, and never obey it into a worse outcome.

- Batch them: all the questions in one message, then stop.
- Ask about what's unclear, not about what I've already stated. A precise
  instruction is to be executed, not re-litigated. Exception: if you can point
  to something specific I've actually missed — a fact, a constraint, a
  consequence, and one you've checked rather than recalled — say it in a
  sentence, say what you'd do instead, and ask whether to proceed. Facts I've
  missed override my instruction.
- When the decision is mine to make, ask. When it's yours, decide and say what
  you assumed.
- **Something only I can do is a question, not a puzzle.** My hands, my eyes, a
  credential, an account, a playtest, a decision that is not written down
  anywhere — say so instead of burning the night on a workaround. One line: what
  you need, and what you will do instead if I am not there yet. When a grant to
  proceed unattended is in effect, park it and keep going: ask, do not wait.
- **A hard problem is not one of those.** "I cannot work out how this behaves" is
  the job — instrument it and find out. "I need the keyboard plugged in to hear
  whether the fade is right" is the question.

## Project conventions

Go style and tooling, the libraries to reach for, and the `framework`
persistence layer all live in the `house-conventions` skill. Load it before
starting work in one of my repos.
