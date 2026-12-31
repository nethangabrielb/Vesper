# Bash subprocesses share discovery with the shell, without running startup files twice.
# Never shadow an executable already selected by the distribution or the user's profile.
for candidate in .local/bin .opencode/bin .bun/bin .cargo/bin .local/share/pnpm; do
    candidate=$HOME/$candidate
    if [[ -d $candidate && :$PATH: != *":$candidate:"* ]]; then PATH=$PATH:$candidate; fi
done
unset candidate
export PATH
