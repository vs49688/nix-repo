{ config, lib, ... }:
let
  cfg = config.settings;
in
{
  options.settings = with lib; {
    primaryUser = mkOption {
      type = types.str;
      apply = x: cfg.users.${x};
    };

    persistPrimaryUserHome = mkOption {
      type = types.bool;
      default = true;
    };

    users = mkOption {
      default = { };

      type = types.attrsOf (
        types.submodule {
          options = {
            fullName = mkOption {
              type = types.str;
            };

            username = mkOption {
              type = types.str;
            };

            email = mkOption {
              type = types.str;
            };

            home = mkOption {
              type = types.str;
            };

            authorizedKeys = mkOption {
              type = with types; listOf str;
              default = [ ];
            };

            gpgKeyId = mkOption {
              type = with types; str;
            };

            sshKeyPath = mkOption {
              type = with types; str;
            };
          };
        }
      );
    };
  };

  config = {
    settings.users.zane = {
      fullName = "Zane van Iperen";
      username = "zane";
      email = "zane@zanevaniperen.com";
      home = "/home/zane";
      authorizedKeys = [
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAsVk0O4Z7F1VJ2aLLT4RBKGSs0UyqzfPZynCQHELXc0zBFw/mjWY8HP4dk578HzaZtyVpBVG3NpCiXUsUH/UmJ6nZ0pLGWfI769ylW3QMeQWF8s3y36gFtc20+H0J87X1Cy7pUN6GvR3qUkE/7jxgZqGDVtRHFPEtGzuhlpBKnTBWWVkaabvo3XeGwv112+jkPy+YxyikWfAXbv8YUAOkoem2o5HblBiSHTVf/VOom3v3VOu64C1mRYmtSAqfk3mWIsRqgrJlajINz1Hf+99nI3/Fly7QSvT26GiI8MhY8XM5//aYsimbI59eLDwZaVAPhRrCh7ttYgLMlQBcWB/UKL0xRXLUQR8bgpsYl1Bh7g7KlCbSn2BHYv6UeVP/TzdTphRHPqJamNSQV05p1Tz1uI+VqoOWyPVd5iWu8fswIPXn2SDqZTGF/vRYZbNNIrDHSgrFylRJfbrXkCIKSNPZlm+axv+LBl6ZMCxR6Uq9cfZQk2XuZWV0y9b48ias5oQqYbCNiQASZUU5GrETswu8xGmBUfmmIgTpgI2rJsXzzPBB09f1q55O8aaFTHZ/Ys9aL/6YsAbnHU/37OsFq7mjPPlmWXRX8BjGCz40s8TWLOsLe3gpkXyIrBhc6+5SHMrC2AdvLM7YBLSpbjIQ7oLZ/xlrniQ+8BYd+S5ivdxXTF/s34PAEaowSR3Q0Y1Iq3vR4K7507xhn2YvvcCu1RS7O5+6gNITax9oumeK5AtgXVKxPwE5JUg+FTD3Vq7beJGebidumBvWRE9aMBp+FFhsByE9blwAOzRhFZLjwC52A3/oJQcntRl1dfsNMKTfvqCiuYAb/n/GfvDqsJCnYNUSFE+xCAyG6CPhyiFWW954B+YM6TxdAPEZgjTJ3T8XC5lsmGqCGXBrDEB8qZF11O7yYfBRnWBhCAcgUiu4vot4jDnd9pLi/8eJfjxOLhKXej91bxH6pFA2skwaBNF6zEI3/pl7zCFIbiVwxiLXBKPNN5uPN0/knLyHhA3dGT8KOcl30dvakOrlqKA3/IO8/HCcE2YmMtC7urT2zHoiJO0gWyNXHtZq2GWuxP/LFQ9szyYIH21MqMUufmUC4NktouwKsS/59j4LK0G9fbD96969sKorqA/nFIlqaAvCCf2jc5beCEXzH5Y02mOBTti1fJnMNYNH6K+XbywI3qiAT64BPt+0M7NysWMfTTZuICJKibkL4MJTi30uBEDPtLHIO/13htN3nL3V+DbPYc4kyd4nTaLncuiQ5ld1NZ+JDKlSUbFb+X0/OijBuPvHxbaQdc1RJieMvvS8iWD4eqGFutftLnWySeoX01VZsaXLjPqcCpfjOKSWyN7+Oc7RMlODtPsmif/enQej6CLvTjVuoTO2WAdUdZ+UBMNbot8QfSfhVsjP1cs4ssHSOB8yJDpp+rPXJtlgqkljAU75J1hwhNbDu1e6mhZe8RD5JGhsqOY0tV9Uc3BKM1bZzRaC8zSTr91H62ElLlunA141rZGYWYClue5pLSiyXINlgUsbgPR7gG7q2ChPbXzlBzx9gZjVQNjSV5t5Ttymq9sPmz/jF0kfy18TzNTolqwDaxrWQCggPts5/EbQfpnBOU8jKJDkMhI/nkylwFMy67tapRYk59AEgc36kq+6OsOdMGmrKACfdwUIcFS7S7ZY4FVJ28ZF+J43D/FcAKYMAcsnnBq5wNs2sfcj1XY4IG5I5KxGJJ6teaqyj9soNcRaVZJL/0HpZB7cWCzhFX7j28VFgCnnvqt5lbC5ffAJf9YHrL0BStfhD6Xd zane@CAPRICA"
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAp0tnEzbGMUExDFGc6SCuwOhxUc5R4PXyKGhzL/mEBl2lbZ+HpH6+ylz/SYetBiboiDcgyzUwGXjfQookfP84OH+EWvuPJQP7bgx5hZ8TB7Cp5kEd4Da5oDMU2vcmtoKW+abw6RPGe93jqPRoFPQ3pCtdN/nfrQuSeKBARtduPonmYhcI3+4+l8GbtAzqZEaWrBWQmOe0G5jKepEoa/ovIaOk2UqW5eK3/pu/NVw5ZxONitExtjEBJ7cb+GlysxXAy6+Kc2or3TiELUWcpRa7QYP+jcIOO6KNGYwA0fEGzYmlzPZgOhCNLm1kTbneNEfOumZbLw5inGT0c7JS9IGyxH+ENNDwq7yYk2zixzWZr5ZBcN0ZX6mK5KLEHR65j9RbAEe8FHbvGeiaG98E/j2EHowB3nWHE4yaUGydg2RLWrngqrTJUS61w0IBp+sXkSDfqvyN1ynjcT9upDcnZVF2xaUSJVaFTaedsmSCCV3NHPBhiPgmTlNifme6VqsybPhdo0KR4g/Y3SlcB1P54/DfT0HS2iEYajJNP1iqW+o9J7APO3A3oWU6dIZmKsc28JiHAaBTrBncCBhj6SZ3CExscTupty1RSS/dZhgEhhHGwKWngRvaEghmPj448vr0aoBFcW+m3dnTyxO+8WYc9gKefUm8FePpLoxxGpGVdzlTnAKB4fZhxSvAIVN8sthETlG48SFFlkzmXBmFK/9+mNovpPRjSs2Oc6TqxCFX4Awf110rRq/YPTKL0guwdUVJPaBKZoJMlwjav1vU/F3OWAZzpyFSM6jTdzl4Wg/AZeGM6bOiXjBVGQF/F2VG/NmVY8m9J5d78zc/zpBo/X9KTG71tR/lJ5gptlT2dpaK27uqoBfRGJNmYCtWi+h6B97OYI6qifAH6keDf20vzzhlQJk9DfMOfiXmKL5EpCmeCEjljehzwp5/7bbilK0MulfJUDdeyZ5E9wxg2phiVIjTNSYIdDcS7WnrbOmEKoKlT4w++1iMflCp2S1rEkl3u4d0wGX5BBc7n/aBkyQ2SQqI5IfujAjZPnMjSyo/u9tBl4dKvRIj2vNPJPfd5XqngczEXnZg/+ybnPXAV/RhrTixOQqJRiior5+nTw1H+lOoeF3xCd6qyfQ9CyMGQrblaj2O5CrSCP3hihPOtGFYkRkJcLuG5zCsU6GdIjt+7a74a7lsR3rccyUIazJMJx6J1Z7o+LG7g8AOKoSabQihX9AF3omk4hpHoVac2oTmFm/tK7ugkXLFNMCETFutxJwiWyB8PEQEzQJN4VRMyFfF2UaxTzScn29upibsoqjOIU6MuP0xVseBpyxpCQnq7cA4ZWuDQrxCIEZJVCtwFATTkRIIzehr1/HP+dbHM28Nq74neNRTN1esWNGDJD1W/fok7KZk3XIogMJ7Pnd65vgwMNl8Rjn75XikqIahQlG8M9gwrnfURH+eGNRSDDB3pVQH+UMhzqiNkwlmFWe+jLLZ9K/b8k59Q7V9eT/LGhu4Er54LO5I/SGwWSkhZtviwnQBELADbKdDZJXnLZz8kfm+FxWBxJv38ILzbLirF3lDRGdIuvJdXrsSBT8+nVpKiQ+nqqYoWSPIt/9U96prr9YHuiR5MADInXD3kGPrhY98JMYTIunFzQQ4HYVfFi22jG43fbLNCPzxatKv5WS3q/mNXE2kBKvCLGP4HuTnEMD1rZ1yhiObC5AkQ5hZCGA5ngCyTwpbhswT3yqPm3jQcxhpqIH5JmmDnF7gcK9yI87JidYOwb3pLFBYebyY2H0nT9479YfWsq2b zane@MORNINGSTAR"
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAKZGgJNnZVrR/Plgr5s4s12a73XAmZyDaNAzfJagznHHgnHgvyfu++pZQMMGz4BqS/hh8KsqwiaWrLrtP2vMVH6VRkXxOAzQluQvWXqxMGebyRZv/cGATQR8y4Djb/Rxno86Eia6vQTmlEpx6MpZN9fQdTtZboygpeD7jVKd+yAkPCEqtILtKy7CJkLwU1S0ry3HnMjIQaWBrmpf1YoWs82XVaXQPQUUY2xctEtd/Zi10c6/TG63fJ2O/N7UjPJRti2fIGfPNFjWz+WGg58ke4H7tf/JqN7jsfifLgc1d8DAra0O5PmmCUOIrRQtE2BnuoiCusWZwtqH8d1TMvMz6wmpNJenfcV2SBgAwOdMO1M8OIsHoqRIh4o3gTCfR7RDl+1T6P5uxbrzyBn8q1dPzSJ8lDkLT4W9Xy9aA+wZu1B2+kaAHVi5nNlzJ+WaLzIiXekoz3YyMVCRBW9/lA8Wyju7XBDMGpU0A5DCNNSbQ4FtAf3z//VconPeJ/aqEnbP7/NtIVW0rsMykHUN9Pn+ZR726o2KrB7TalZTv169N1HZat7G6y1QfIM1VvwemQDDDf9HmKL7HIVmMucRnW8ZBXi8UO4XIQOJvWuqRMpt3mIMcuTx/VNknw+kFXg6e5EcvAVvtD216EAgWfmhei2Z8aUIEPpHzDrQBvM+Babd3TpFFCs+fjjybA8c0tdJfAOGY5F0CRrt9oyJ1KHyGqD5iNpTHHdfIDvV7FZ0iNyf7gQUwD6/wdrrIjWfyA19JfUzdoNoYJdAPBtZYTnD3c8RXNAqRvg2DGGxJDOdUgk597Bj0U6lJoCYwKoSsk1EZEtxNidZ5JKbjbyNySdpdsQkwxHJgn40vKXw1R+m2p1UwU/FODIE1Y6wNH0W5RodydqEGh5QU+KPzfRj4Tb8FmJSnP+pKUMqdErP6nLKremoZdjQuu0tnnhegt7YuicTBK67UnG3AjbuvNrD1kGdNoQ4E+vM23A/XPFSG1IrJm6qJ7YeT4twAWODj6pBM0WCQ3gYiDY4cZWu4LH0Gzu884k1WgMAEG3zNKyJqb9Nt/zoLL0k97ahcysycyuQV3vzswOD8EIEwVzBeJzHiBhP8EkdL389nawnbLb1hs9UkK4IH8vv44CkooEonOeCQEjoeu/AUkBLaKI+pYVwbEb96FYt26xl4drOzyiydFNprXe0FO5ebqSaKrqpisuKHASj/EFG+yAuXUlXnM9xfEv2bbxn0rUW8Kvg1Tp0Ku4akIGGlQzNscfH1w2Hg4svljw7YLBNgiv4iCCu3925n26Kfs5Uzw+BdV7jrVsqE3hdGLL0o5q3Otb9BDkwFP3Gb0w8xv3aHkGxo7lmVfiETX2Jgl/eAicKEuu22z8MGDdZ6UPBmrTZSaEUCWEkpyi/xkk33yh3iqNGKmbySE8GqbNX7FcAOdH1usq+YAJBIUuQKtnjSTuea/+vlYTcc3D7NL4EW0E461cme2avWL3qveBqZLHkuhJVm1tV53MEwIy6DlLAL8Gnn7wuBEZJnrSF7K3ITryE2PzAdYRC2tDyjiAohlywmoaDyZfR7lSJuJq8blos9V/fodNvX52yPPJOz98/SSAR2DVtSHXcxGpCFhp5oinb2SbHFQxAGj1qSzhw6O+PbgZ1mr/I7VsQPnYPAYqpcdqtuuc37i9S68rbSmiH8XXikmZKpp+bZ34DcnpwUUfiRfIhj0/by4V1Qp2+ALz+8CPDwuaGk5Ssr8a9mbsV0gCFxt8JrMcrxeAAtwgjCEl0G6ySw4y6rZ/RxCSy5RKsxjDnq zane@ZAIR"
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVA5PoCjOGq7kMyI8Pa7oNdNCpbZPcYW1XVrf7hJd1CyLN3YK7RJBN7feGj8qU0UbY2pUClC7TRXndqNu5o89QfldkxuWuXZV4zag+jugteuT5sYBR5eNt/sN4tNQ4l6eLN98A+Shy0dhpQCDeEqbMhPi76L3exmuwBT9YGUOHXQZuPhZYjyHFpqjwu/Kv943TP1zdwyGjVc/ijVL68lZn5jTULehJyOwnk1IfToIvGCwp8Nzs8TOJFmBM7mR97wzt8l0+C43Oi9tox61gjQOImrJyqBC3Inv7e+8x2PHhFTcG7jC3WX/VaHF3xMA3Uxv+r8wSxr/ag0JQxBDhhniJC9HR9HV5qIcXj7e04lteDKi4FCIgx0KJPkEeCV6l4ju2Sc7ApfuSbGSwYUTlHMEQa3mD3+gG3dJB0RCmW2awa9FVB5LOvkIznY20M4tDS5gjj9aZ3IEBiGKzAi35H5icHYdtvTvP/LYcpXJg9wk8XOmtVsyu5i4cNqo9ncyb+WyUvI45hr7zbh2nMFryUj74ITaHzvKSg4Vjnl6uuilB/J6qllLVmNtPtpJrM2vbT+rxtxvR+Tkn4WImWaJ22667mBLD23bm5QYNlDA/XOJnuiMfVHVThPgwNxYlFCHrC5tqOdJLtBU7wCEVikVa79OheLkiMRCFCdE2/L507E3z5s6MxyRP+Wi/DhZj5ISdy7uoSMrNYJglvRBca0JAQiVISgGZeR95au1dNRG0kJ2uTm+CHoekFeLgY+tPmM8MsYrbYFUzfrehrIpxHBtduKzRCOcpFOiS4/pSLYVCuw6LzTdnJ3jtNhfpd/GteIGfFtH/wYVu1F+LFlkfLF3Uo3pnKJrSkfNxIZZVo36ZgNg2mXAtkc75/RkeVNdPD4B1NTEF/WFkcCJpKnO8cPMrQYvCjgmJvsEDhFSXhrYFESYbhFbxs/W02SabihU7wUd5jGBwZc4YZocVTMFPDdJOerd/0a4kC6G4IRgdS1wgwhfYVqwyBJa2V1iXPmAXsL49IlGSd0lpi7u026Q7f0uxiUAINdHch2S78bDpkhZ7ln4tEEm90EIsd+hVogwGE1kMcysVMnWrd0wEvHNtv7y3kOV9bjaWxDHRlFpL9lT73jBECXgp0keNdYAhqm8mgRPUDGMcyxPzpDFWdxVezT1HX6ukfWdCdfskzOjqoES8FY6Mn6g8qRmPLzxZ6wOEKL4+klrbercU0qQ3cGKOe4Qo9angP6VWfqVhFheq/ew7W2OEvl27Y4095i5LpDiYo6hI51hYfX5ZxDsoTJP2klUzbnnZ9XY/v68aaQeSpATbKfEwWBLSWAfNe2i/PJ/heruSO4wd8/JmGhdEmO0j/m45+VxrTFeDZR14cAL6gwxJHwtU+5f3Wbw+DGZ1jzFteFBk3YyltitoKXt0MkW46BhKoqSR52TrQ8cMfbFl93X4eBt5CX7ZP5xiU0dmhA1kCBh7SvE1ee828r6/YpfAHkyHRX4uc/ct3SbHjKTuCiTDkn2PuGYkFZtIudfAynD3Yj52U1Cjwb1SFDqNq4wO/q82F1aiIH9DK5jC9Ewp8ACvZ6CEx7u0mYy1GzXL1sb6arjncFKn4eIrLv/Lnv9GPxBJZ13QcjbQ+WOCQ4K9gULdDnhqcpTLu90JLwM7kTxFsIII+egxXxTE6BBXe+g2zSFwYRTQTkMix00eecuazrAtpvxQe2PgBKzv4YBMYCqxXP+EGWMb5oeWJhygswiuqLjRu6fnOZFI1AJstBZWXuuhH+oGdLN9zXkKv8+2+AfBeZQLVjCr7 zane@TWILYSPARKLE"
        "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAVfW40smQk8a4Eojyo8yPoq1i2cFUSJT8Bf9XKylzTxqcQWslRR7FBRC8G7mQMAEWvVgGg6PqgBazU5NAfAlKPpA8XKIRx2SSxqnbXxAly3Ts18fxIc0GjHittKwFwcXf6j7CxYSFp4ZkMza67XzXPT8xnyrjzGfftNTYUUSD0IHwaXJXdORIv7QymKn9doe2FKdF52Kl6cENu+Iu/b2nxVOXFKjl74g5CKmnS3V5U8NaVCWbaGurDC5DQHyZoouoMIMhZ78LiG9p3BhQqG1RPE4gm1eSkZ8ffXNBPPZcS5l1Itd8EjLZD2UlCq52ob1NCLy1zR4SywkwBh7aOJVr7l5ss8Y/3ZpwFGr9RtUH403Gb+dZjeB1XW+RXhcJZWegYEVoL052y/CFmiJ6szoWuUpn0wghm0Qm3qbY97xV6Gbyqi1NzLtbvVs5WqTf3RrVFMW/8pkaGdIR0uhxbByCII2W2b5TiTMQWcBR7ycmPkJAGaVRRJdWwCSZWzjPxp9DKsvwQCWb6meVhVekfQLJeV8VAi3xrqxiRojbOzvy71ax2oTrkoRMrTlZwyX0k8ZNhwUdac4PB0mlfHm6x4BBvxqlOAbAUmGUCCG0QDRAzDdHFqMuzQdbRvkth1hU82ABWPsLZgaMUrTUcin6Pj1BdXsomFE/cyDbRBxCg01F2E50OWCBbzeXVFcS70yCqIgarzFni0rVUkmVr9wTq8Ntdvx7/n3WTqxnPGFufve/fniwBzw9EEfSv0HLd7+NSoF+DcUrup2jxgeGT432sw1HWmDFbMldOT4HvGKAIXFOz661YqNXKjuvbsCr3hv6OYQzG9V0j5X5+J0cAPZgimASbzfaLtzqXYm4KZQw0DPGoFbLZsSS/8XyVXBWGUUNXYSi7AYPoan22HZgy4GXiU5ZaYMdL16MWHbnmuL5LdCOBSMi5zeZn5I2TekCRhfWBYn80aejRn9hF0DWMQ+wj2OgoxOEOAtrcqkTU6p5ivUt838e532JCFhMTqBkWTG4Csk5p+utlCWhrHunD5oZMEWfS+M+85HpVBmD/PZthsrmUaX3dqvD46VL2A6iPefzvXq/vCuDa7bPOs2s7y8vaSD3CXY/wV67qpnn2MNiUePbu/s0o85W1oyX/ZDOrnX0jpePajDFDrPLzvhIBhjfS9wY07ZI0IbviGC+ErcEBmqWmLPQS8yP+QvK3INGl/yJw9hygFrSSssO0omf5+dw4YZQRn9KICfyff8RdWcZ1pM6oveq5FHHcSc6eZ6secMZS/KWlpWiaIgZyYe7doYQGBleOa7Bbt/sZIbVoFI3hDzDO9cgDXrmBCAN3MwiNQM0a2pQKHrl+AiBnRMl/Ws5HIUSej7vFufzqEiyIF2m5fWC+4qXgC3oF9zCcWtuPzkPNnQPmaE0S7NvLwU7IQsFGwaOGKKTNgfovcceb+HcdZlIU+1FFiy9qpcFawFKkiooTAsqcbU6zCYh306AUs6sQC+sxcuaBEi0w2FCKHo+lNmd7du3xp3d+9Rwo5LdxaVJQCg3mPiikvLa8GKUr9/DTWRp7LMW6BAzCfX1/kncry357RJBZEqJ1R1BWgOyUqX2oZu4KucSg/SxEaJSe23rIe3iPBRKSvC00KfqfL8IhZb+2fQ1YR7iq2n2jAzIy5bhzT6kmpdj8WL/FKMaLFzphlGNLUkMlrfWNeUbg9RkhPYZ5h8FhNrU3PdM0Bxqg0GCCdd9wz/aPGt0Os7xuYk1fp8Fi0aFnnGRkP4fNjGN+YH2mhccJZ2i7qyYxASVNkA4iZ9A zane@ANGELUS"

        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICQqC8v/hceBfP6rdON3euJWeWcQpYF1ffI+zUr8htar zane@MORNINGSTAR"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPwrKUP67Uxm6ORu9fQ6+LE5w3QGs9+g+pZzybDT23oG zane@Zanes-MacBook-Air.local" # Until I swap macos
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFrcEacia3770e1ATlIUwVyEKoJulqpoLHjH6PUH06Fk zane@ANGELUS.local" # Until I swap macos
      ];
      gpgKeyId = "61AED40F368B6F269DAE389268616B2D8AC4DCC5";
      sshKeyPath = "~/.ssh/id_ed25519"; # FIXME: Swap one GitHub and Forgejo support mldsa44-ed25519
    };
  };
}
