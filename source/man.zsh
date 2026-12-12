#!/usr/bin/env zsh

export HELPDIR='/usr/share/zsh/5.9/help'

if ! [[ -d "${HELPDIR:a:h}" ]] { {
  print -r "${${(%):-%x}:t}: warning: path '${HELPDIR:a:h}' doesn't exist" \
    $'\t$HELPDIR '"($HELPDIR) is an invalid dir"
} >&2 }

source "${${(%):-%x}:a:h}/list-all.zsh"

# ——————————————————————————————————————————————————————————————————————————— #

function man help tldr () {
  setopt local_options warn_create_global

  # the name with which this function was called
  #  (usually the same as `$0`, but this is just to make sure)
  local -r FUNCNAME="${(%):-%N}"

  # if we were called by `run-help` - call `man` directly & quit immediately
  #  this prevents the recursion issue that's been bugging me for so long
  if [[ "$FUNCNAME" == 'man' ]] && (( $funcstack[(Ie)run-help] )) {
    command man "$@"
    return $?
  }

  local -r error=$'\e[31m'"$FUNCNAME"$'\e[m:'

  # if the input is `man all`, or `help -l`, etc., then pass the
  #  job onto one of those dedicated functions
  if [[ "$1" == (-(-list|l)|all) ]] {
    "$FUNCNAME::list_all"

  } elif [[ "$FUNCNAME" == 'tldr' ]] {
    # otherwise if the `$0` was `tldr`, then I assume that I actually meant
    #  `tldr`, so run that command as-is
    command tldr "$@"

  } else {
    # finally, if the input wasn't `man/help all` and `$0` wasn't `tldr`,
    #  pass it on to the main function, which handles both `man` and `help`
    man::main "$@"
  }

  return $?
}

# ——————————————————————————————————————————————————————————————————————————— #

function man::main() {

  # if we background one of the functions, make sure that we don't
  #  keep trying to check if there's another option
  local -ri 10 SIGTSTP=$(( 128 + signals[(i)TSTP] - 1 ))
  local -r pager=${=PAGER:-less}

  local -i 10 retcode=0

  # —— Setup & Input Parsing —————————————————————————————————————————— #

  # find the first option that is `--`, or which doesn't begin with `-`
  local -ri 10 last_opt_idx=$@[(i)(--|[^-]*)]
  local -ra options=( "$@[1, last_opt_idx - 1]" )

  shift last_opt_idx-1
  if [[ $1 == -- ]] shift

  # ————————————————————————————————————————————— #

  local -l section

  if [[ # if we're running `man`, and there's a second input,
    $FUNCNAME == man && -n $2 &&
    # then check if the first input is a valid section
    "$1:l" == [0-9n](|cc|g|m|p(m|cap)|ssl|t(cl|iff|k|ype)|x)
  ]] {
    section=$1
    shift
  }

  # ————————————————————————————————————————————— #

  if ! (( $# )) {
    echo "$error must enter a command" >&2
    return 1
  }

  # ————————————————————————————————————————————— #

  # if a section was given, or some options were given, then only try `man`
  local -ri 2 only_man=$(( $#section || $#options ))

  local page="$1"

  # —— run-help ——————————————————————————————————————————————————————— #

  # if a section was specified, then it can't be `run-help`
  if [[ -n "$HELPDIR" && $only_man -eq 0 ]] {
    if   [[ "$page" == '.' ]] { page='dot'   } \
    elif [[ "$page" == ':' ]] { page='colon' }

    if [[ -r "$HELPDIR/$page" && "$page" != 'compctl' ]] {
      "${(@z)pager}" "$HELPDIR/$page"

      retcode=$?
      if (( retcode == 0 || retcode == SIGTSTP )) return retcode
    } else {
      ## TODO: go fish !
    }
  }

  # —— man ———————————————————————————————————————————————————————————— #

  # if a section was explicitly passed, assume u wanted `man`
  # nb: `$section` is unquoted here, so we don't have issues w it being empty
  command man "$options[@]" -- $section "$page" 2>/dev/null
  retcode=$?
  if (( retcode == 0 || retcode == SIGTSTP )) return retcode

  # —— tldr ——————————————————————————————————————————————————————————— #

  # I'm making the decision that if a section was given, to not use `tldr`
  if ! (( only_man )) {
    command tldr "$page" 2>/dev/null
    retcode=$?
    if (( retcode == 0 || retcode == SIGTSTP )) return retcode
  }

  # —— No Matches ————————————————————————————————————————————————————— #

  { # finally, if none of the commands had an entry, throw an error
    echo -nE "$error no entry for '$page'"

    # if they passed a section, use a different error message
    if [[ "$section" ]] { echo -E " in section $section"
    } else { echo $'.\n'"Checked 'man', 'run-help', and 'tldr'" }
  } >&2

  return 1
}

# ——————————————————————————————————————————————————————————————————————————— #

# spell:ignore TSTP
