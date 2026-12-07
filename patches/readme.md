This folder is supposed to contain optional patches for Bitcoin Core source code.  
These patches will be applied during a build process of the Docker image in case if `$PATCH="true"` (see `Dockerfile` and `docker_build.ps1` for details).

Note: `NN-*.patch` files are supposed to be Git "diffs", not "commits" (i.e. must be products of `git diff ...` instead of `git format-patch ...`).
