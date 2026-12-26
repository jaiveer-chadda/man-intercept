#!/usr/bin/env zsh

# —— $HELPDIR setup ————————————————————————————————————————————————————————— #

export HELPDIR='/usr/share/zsh/5.9/help'

if ! [[ -d "${HELPDIR:a:h}" ]] { {
  print -r "${${(%):-%x}:t}: warning: path '${HELPDIR:a:h}' doesn't exist" \
    $'\t$HELPDIR '"($HELPDIR) is an invalid dir"
} >&2 }

source "${${(%):-%x}:a:h}/list-all.zsh"

# —— man help tldr () ——————————————————————————————————————————————————————— #

function man help tldr () {

  setopt local_options warn_create_global typeset_silent

  # the name with which this function was called
  #  (usually the same as `$0`, but this is just to make sure)
  local -r FUNCNAME="${(%):-%N}"

  # if we were called by `run-help` - call `man` directly & quit immediately
  #  this prevents the recursion issue that's been bugging me for so long
  if [[ "$FUNCNAME" == 'man' ]] && (( $funcstack[(Ie)run-help] )) {
    command man "$@"
    return $?
  }

  # ————————————————————————————————————————————— #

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

  # ————————————————————————————————————————————— #

  return $?
}

# —— man::main() ———————————————————————————————————————————————————————————— #

function man::main () {

  local -ra PREFIX_PAGES=(
    bundle cups cupsd dotnet ffmpeg gcov gdal gh git gpg libcurl npm openssl
    package pcap port postfix provider security shazam slapd ssh tapi vfs
  )

  # if we background one of the functions, make sure that we don't
  #  keep trying to check if there's another option
  local -ri 10 SIGTSTP=$(( 128 + signals[(i)TSTP] - 1 ))
  local -r pager=${=PAGER:-less}

  local -i 10 retcode=0

  if [[ $1 == -- ]] shift

  # —— Setup & Input Parsing —————————————————————————————————————————— #

  local -a options
  local -l section

  if [[ $FUNCNAME == 'man' ]] {
    # find the first option that is `--`, or which doesn't begin with `-`
    local -ri 10 last_opt_idx=$@[(i)(--|[^-]*)]
    options=( "$@[1, last_opt_idx - 1]" )

    shift last_opt_idx-1
    if [[ $1 == -- ]] shift

    # ————————————————————————————————————————————— #

    # make sure that there's an input after the current one
    # then check if the first input is a valid section
    if [[ $2 && "$1:l" == [0-9n](|cc|g|m|p(m|cap)|ssl|t(cl|iff|k|ype)|x) ]] {
      section=$1
      shift
    }
  }

  # ————————————————————————————————————————————— #

  if ! (( $# )) {
    echo "$error must enter a command" >&2
    return 1
  }

  # —— format complex pages ——————————————————————————————————————————— #

  local page=$1
  if (( $PREFIX_PAGES[(Ie)$1] && $#2 )) page="${(j:-:)@}"

  # —— only `man` ————————————————————————————————————————————————————— #

  # if a section or options were given, then only try `man`
  if (( $#section || $#options )) {
    # nb: `$section` is unquoted here, so we don't have issues w it being empty
    command man "$options[@]" -- $section "$page" 2>/dev/null
    retcode=$?

    if (( retcode )) { {
      echo -nE "$error no entry for '$page'"
      # if they passed a section, add some more info to the error message
      if [[ "$section" ]] { echo -E " in section $section" } else { echo }
    } >&2 }

    return retcode  # don't try anything else
  }

  # —— run-help ——————————————————————————————————————————————————————— #

  if [[ $HELPDIR == /* ]] {
    if   [[ $page == . ]] { page='dot'   } \
    elif [[ $page == : ]] { page='colon' }

    if [[ -r "$HELPDIR/$page" && $page != 'compctl' ]] {
      "${(@z)pager}" -- "$HELPDIR/$page"

      retcode=$?
      if (( retcode == 0 || retcode == SIGTSTP )) return retcode
    } else {
      ## TODO: go fish !
    }
  }

  # —— man ———————————————————————————————————————————————————————————— #

  # don't pass `$section` or `$options` here, since we know they're empty
  command man -- "$page" 2>/dev/null
  retcode=$?
  if (( retcode == 0 || retcode == SIGTSTP )) return retcode

  # —— tldr ——————————————————————————————————————————————————————————— #

  local tldr_colour=auto
  if [[ -t 1 && -z $NO_COLOR ]] tldr_colour=always

  command tldr --color=$tldr_colour -- "$page" 2>/dev/null
  retcode=$?
  if (( retcode == 0 || retcode == SIGTSTP )) return retcode

  # —— No Matches ————————————————————————————————————————————————————— #

  # finally, if none of the commands had an entry, throw an error
  echo -E "$error no entry for '$page'." \
    $'\n'"Checked 'man', 'run-help', and 'tldr'" >&2

  # ——————————————————————————————————————————————————————————————————— #

  return 1
}

# ——————————————————————————————————————————————————————————————————————————— #

# spell:ignore cupsd gcov gdal shazam tapi tstp
