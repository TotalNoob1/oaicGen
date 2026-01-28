#!/bin/bash

#Got this function from github user Richard Hansen. Works well. Just have to be able to use bash 
log() { printf '%s\n' "$*"; }
error() { log "ERROR: $*" >&2; }
fatal() { error "$@"; exit 1; }

# appends a command to a trap
#
# - 1st arg:  code to add
# - remaining args:  names of traps to modify
#
trap_add() {
    trap_add_cmd=$1; shift || fatal "${FUNCNAME} usage error"
    for trap_add_name in "$@"; do
        trap -- "$(
            # helper fn to get existing trap command from output
            # of trap -p
            extract_trap_cmd() { printf '%s\n' "$3"; }
            # print existing trap command with newline
            eval "extract_trap_cmd $(trap -p "${trap_add_name}")"
            # print the new trap command
            printf '%s\n' "${trap_add_cmd}"
        )" "${trap_add_name}" \
            || fatal "unable to add to trap ${trap_add_name}"
    done
}
# set the trace attribute for the above function.  this is
# required to modify DEBUG or RETURN traps because functions don't
# inherit them unless the trace attribute is set
declare -f -t trap_add

uesSetup() 
{
  local UENum=$1
  for (( i=1; i <= UENum; i++ )); do
    ip netns add ue$i
  done

}


uesDelete() 
{
  local UENum=$1
  for (( i=1; i <= UENum; i++ )); do
    ip netns delete ue$i
  done
}

checkAndAddDir()
{
    if [ ! -d "$1" ]; then
        mkdir $1
    fi
}

trap "kill 0" EXIT

checkAndAddDir "$FilePath"
checkAndAddDir "$FilePath/ricLogs/"
uesSetup $NumOfUe
ip netns list

srsepc > $FilePath/ricLogs/srsepc.log 2>&1 & pidSRSEPC=$!
echo "srsepc is running with PID ${pidSRSEPC}."
trap 'kill -s SIGINT '"${pidSRSEPC}"'; echo " srsepc stopped " ' INT

sleep $SleepTime

export E2NODE_IP=`$E2NODE_IP`
export E2NODE_PORT=$E2NODE_PORT
export E2TERM_IP=`$E2TERM_IP`

srsenb $srsenb > $FilePath/ricLogs/srsenb.log 2>&1 & pidSRSENB=$!
echo "srsenb starting with PID ${pidSRSENB}."
trap_add 'kill -s SIGINT '"${pidSRSENB}"'; echo "srsenb stopped"' INT


echo "Waiting for RIC state to be ESTABLISHED"

sleep $SleepTime

timesLooped=0
while [[ -z "$(cat $FilePath/ricLogs/srsenb.log | grep "RIC state -> ESTABLISHED")" ]] 
do 
    trap_add 'exit 0' INT
    sleep 10
    timesLooped=$(( $timesLooped + 1 ))
    echo "Have checked for the ${timesLooped} time. You may need to restart the e2term-alpha pod if it takes to long.  "
    echo "Use the following command if needed. Make sure to exit! Use crtl + C"
    echo "sudo kubectl delete pod -n ricplt -l app=ricplt-e2term-alpha "
done

trap 'kill -s SIGINT '"${pidSRSEPC}"'; echo " srsepc stopped " ' INT
trap_add 'kill -s SIGINT '"${pidSRSENB}"'; echo "srsenb stopped"' INT

current=$(find $FilePath/* -maxdepth 0 -type d | grep -c .)
filler=1
actual=$(( $current - $filler ))

echo "RIC state ESTABLISHED"
mkdir $FilePath/test_${actual}/
