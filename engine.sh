#!/usr/bin/env bash

if [[ $1 == "" ]]; then
    echo "No command specified."
elif [[ $1 == "help" ]]; then
    echo "
Commands:
    help
    build            <engine_name>
    run              <engine_name>
    debug            <engine_name>
    clean
    tourn add        <engine_name>
    tourn remove     <engine_name>
    tourn remove_all
    tourn build
    tourn list
"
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
elif [[ $1 == "clean" ]]; then
    mkdir -p bin
    rm -rf bin
    mkdir -p bin
elif [[ $1 == "tourn" ]]; then
    touch .TournamentList
    if [[ $2 == "add" ]]; then
        if [[ $3 == "" ]]; then
            echo "No engine selected."
        else
            sed "/^$3\$/d" ./.TournamentList > .TournamentList.tmp
            mv .TournamentList.tmp .TournamentList
            echo $3 >> .TournamentList
        fi
    elif [[ $2 == "remove" ]]; then
        if [[ $3 == "" ]]; then
            echo "No engine selected."
        else
            sed "/^$3\$/d" ./.TournamentList > .TournamentList.tmp
            mv .TournamentList.tmp .TournamentList
        fi
    elif [[ $2 == "remove_all" ]]; then
        touch .TournamentList
        rm .TournamentList
        touch .TournamentList
    elif [[ $2 == "build" ]]; then
        mkdir -p bin
        while read e || [[ -n $e ]]; do
            mkdir -p bin
            odin build uci_builder -define:ENGINE=$e -out:bin/$e.bin -o:speed
        done <.TournamentList
    elif [[ $2 == "list" ]]; then
        cat .TournamentList
    fi
else
    echo "Invalid command '$1'."
fi
