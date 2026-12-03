#!/bin/sh

if [[ $1 == "" ]]; then
    echo "No command specified."
elif [[ $1 == "help" ]]; then
    echo "Commands:\n    help\n    build <engine_name>\n    run   <engine_name>\n    debug <engine_name>"
elif [[ $1 == "build" ]]; then
    if [[ $2 == "" ]]; then
        echo "No engine selected."
    else
        mkdir -p bin
        odin build uci_builder -define:ENGINE=$2 -out:bin/$2.bin -o:speed
    fi
elif [[ $1 == "run" ]]; then
    if [[ $2 == "" ]]; then
        echo "No engine selected."
    else
        odin run uci_builder -define:ENGINE=$2 -o:speed
    fi
elif [[ $1 == "debug" ]]; then
    if [[ $2 == "" ]]; then
        echo "No engine selected."
    else
        odin run uci_builder -define:ENGINE=$2 -debug -sanitize:address -o:none
    fi
else
    echo "Invalid command '$1'."
fi
