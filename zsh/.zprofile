# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:/Users/it/.docker/bin"
# End of Docker Desktop section.

# Apex CLI and component scripts
export PATH="$HOME/.local/bin:$HOME/.apex/scripts:$PATH"

# Homebrew (Apple Silicon & Intel compatible)
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv zsh)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv zsh)"
fi
