#!/bin/bash

declare -A defaultOptions
TEMP_FILE=$(mktemp ./templete5gSetup.sh.XXXXXX)
cp templete5gSetup.sh $TEMP_FILE
trap "rm $TEMP_FILE; exit 0;" EXIT

fileName=runTest
numUE=2
confFile=""

defaultOptions=(["E2NODE_IP"]="hostname  -I | cut -f1 -d' '" 
                ["E2NODE_PORT"]="5006" 
                ["E2TERM_IP"]="kubectl get svc -n ricplt --field-selector metadata.name=service-ricplt-e2term-sctp-alpha -o jsonpath='{.items[0].spec.clusterIP}'" 
                ["srsenb"]='--enb.n_prb=100 --enb.name=enb1 --enb.enb_id=0x19B --rf.device_name=zmq --rf.device_args="fail_on_disconnect=true,tx_port=tcp://*:2000,rx_port=tcp://localhost:2009,id=enb,base_srate=23.04e6" --ric.agent.remote_ipv4_addr=${E2TERM_IP} --log.all_level=warn --ric.agent.log_level=debug --log.filename=stdout --ric.agent.local_ipv4_addr=${E2NODE_IP} --ric.agent.local_port=${E2NODE_PORT} --slicer.enable=1 --slicer.workshare=0 '
                ["srsueUE1"]='--rf.device_name=zmq --rf.device_args="tx_port=tcp://*:2010,rx_port=tcp://localhost:2300,id=ue,base_srate=23.04e6" --usim.algo=xor --usim.imsi=001010123456789 --usim.k=00112233445566778899aabbccddeeff --usim.imei=353490069873310 --log.all_level=warn --log.filename=stdout --gw.netns=ue1'
                ["srsueUE2"]='--rf.device_name=zmq --rf.device_args="tx_port=tcp://*:2007,rx_port=tcp://localhost:2400,id=ue,base_srate=23.04e6" --usim.algo=xor --usim.imsi=001010123456780 --usim.k=00112233445566778899aabbccddeeff --usim.imei=353490069873310 --log.all_level=warn --log.filename=stdout --gw.netns=ue2'
                ["SleepTime"]="5"
                ["FilePath"]="./results"
                )


printFlags() {
    echo "Here are all allowed flags:"
    echo " -h : Prints this information"
    echo " -d : Shows the default settings of an option. Note for multiple options you must use the flag each time. For example ./createRunScript -d E2NODE_PORT -d E2NODE_IP"
    echo " -c : Changes the default settings of an option. Example ./createRunScript -c \"E2NODE_PORT 4003\" or ./createRunScript -c \"E2NODE_IP hostname  -I | cut -f1 -d' ' "
    echo " -n : Sets the file name used. Default runTest"
    echo " -u : Sets the number of UES. Default 2. For more ues you will need to add their configuration"
    echo " -l : List all the options"
    echo " -f : Configuration file that you can use to add and change options to."
}

addsrsueUE()
{
    local num=$1
    for (( i=1; i <= num; i++ )); do  
        echo 'srsue $srsueUE'"$i"' > $FilePath/ricLogs/ue'"$i"'.log 2>&1 & UE'"$i"'=$!' >> $TEMP_FILE
        echo "trap_add 'kill -s SIGINT '"\${UE$i}"'; echo "UE$i stopped" '" INT  >> $TEMP_FILE
        echo 'echo "UE1 is running with PID ${UE'"$i"'}."'  >> $TEMP_FILE
        echo >> $TEMP_FILE

    done
}

readConf()
{
    local name=$1
}

listDefaults()
{
    for val in ${!defaultOptions[@]}; do
        echo $val : "${defaultOptions[$val]}" 
        echo
    done
}


while getopts 'hln:u:d:c:f:' flag; do
  case "${flag}" in
    h)  printFlags ; exit 0 ;;
    d)  info+=("$OPTARG") ;;
    l)  listDefaults ; exit 0 ;;
    c)  change+=("$OPTARG") ;;
    n)  fileName="${OPTARG}" ;;
    u)  numUE="${OPTARG}" ;;
    f)  confFile="${OPTARG}" ;;
    *)  echo "Unknown flag." ; printFlags ; exit 1 ;;
  esac
done

if [[ "$info" ]]; then
    for val in "${info[@]}"; do
        echo "$val : " ${defaultOptions[$val]}
    done
    exit 0
fi

if [[ "$change" ]]; then
    for val in "${change[@]}"; do
        defaultOptions[$(echo $val | cut -f1 -d " ")]="$(echo $val | cut --complement -f1 -d " ")"
    done
fi
STANDARD='$NumOfUe '
export NumOfUe=$numUE


if [ "$numUE" -gt 2 ]; then
    echo "Note for more than two UEs you will have to add a srsueUE3, srsueUE4, etc entry to the defaultOptions. It you can either do so by manually changing this file or by using the -c flag. I have only the default configuration for two UEs "
fi
addsrsueUE $numUE

if [[ "$confFile" ]]; then
    while IFS= read -r line; do
        if [[ "$(echo $line | cut -f1 -d " ")" == "sudo"  ]]; then
            # if [[  ${defaultOptions[$(echo $line | cut -f2 -d " ")]} ]]; then
            #     echo EXIST
            # else
            # defaultOptions[$(echo $line | cut -f2 -d " ")]=""
            TEMPNAME=$(mktemp $(echo $line | cut -f2 -d " ")XXXX)
            rm $TEMPNAME

            echo "$(echo $line | cut -f2 -d " ") $(echo $line | cut --complement -f1 -d " " | cut --complement -f1 -d " ") > \$FilePath/rictest_\${actual}/$TEMPNAME.log 2>&1 & \$$TEMPNAME=\$!" >> $TEMP_FILE
            echo "trap_add 'kill -s SIGINT '"\${$TEMPNAME}"'; echo "$TEMPNAME stopped" '" INT  >> $TEMP_FILE
            echo 'echo "'$TEMPNAME' is running with PID ${'"$TEMPNAME"'}."'  >> $TEMP_FILE

            # fi
            # defaultOptions[$(echo $line | cut -f2 -d " ")]="$(echo $line | cut --complement -f1 -d " " | cut --complement -f2 -d " ")"
        else
            TEMPNAME=$(mktemp $(echo $line | cut -f1 -d " ")XXXX)
            rm $TEMPNAME

            echo "sudo -u $USER $(echo $line | cut -f1 -d " ") $(echo $line | cut --complement -f1 -d " " ) > \$FilePath/test_\${actual}/$TEMPNAME.log 2>&1 & \$$TEMPNAME=\$!" >> $TEMP_FILE
            echo "trap_add 'kill -s SIGINT '"\${$TEMPNAME}"'; echo "$TEMPNAME stopped" '" INT  >> $TEMP_FILE
            echo 'echo "'$TEMPNAME' is running with PID ${'"$TEMPNAME"'}."'  >> $TEMP_FILE
            
        fi
        echo "sleep \$SleepTime" >>  $TEMP_FILE
        echo >> $TEMP_FILE
    done < $confFile
fi

for val in ${!defaultOptions[@]}; do
    export $(echo $val)="$(echo "${defaultOptions[$val]}")"
    STANDARD+=' $'"$val"
done
echo "wait" >> $TEMP_FILE


envsubst ''"$STANDARD"'' < $TEMP_FILE > "$fileName.sh"

chmod +x "$fileName.sh"