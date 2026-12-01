# tools/pstack-sync

Studio's daily FLEET-GATES re-apply script and its tests, kept here so the script can be reviewed with this repo.

Studio's `~/bin/pstack-sync` must match the `pstack-sync` file in this directory.

`promote-next.sh` is an optional apply-now helper. On Studio it lives at `~/pstack-sync/fleet-gates-patch/promote-next.sh`. Run tests with `/bin/bash ./rollback-test.sh` and `/bin/bash ./e2e-test.sh` from this directory; they use temp dirs and fixtures and do not write the live Studio trees.
