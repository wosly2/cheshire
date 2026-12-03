package uci

import "base:intrinsics"
import "core:fmt"
import "core:sync"
import "core:thread"

import "../chess"

Engine :: struct {
    data:          rawptr,
    init:          proc() -> (engine_data: rawptr),
    clean_up:      proc(engine: rawptr), // `clean_up` is optionally defined
    uci_go:        proc(engine_data: rawptr, params: GoParams, ctrl: ^SearchControl) -> (best_move, ponder: chess.Move),
    uci_handshake: proc(engine_data: rawptr) -> (author, id: string),
    uci_new_game:  proc(engine_data: rawptr),
    uci_position:  proc(engine_data: rawptr, starting_pos: chess.Board, moves: []chess.Move),
}

GoParams :: struct {
    wtime, btime, winc, binc: Maybe(int),
    movetime, depth:          Maybe(int),
    infinite:                 bool,
    perft:                    bool,
}

/* == ASYNC == */

SearchControl :: struct {
    stop: bool,
}

request_stop :: proc(ctrl: ^SearchControl) {
    sync.atomic_store_explicit(&ctrl.stop, true, .Relaxed)
}

stop_requested :: #force_inline proc(ctrl: ^SearchControl) -> bool {
    return sync.atomic_load_explicit(&ctrl.stop, .Relaxed)
}

SearchJob :: struct {
    engine: ^Engine,
    params: GoParams,
    ctrl:   ^SearchControl,
}

SearchState :: struct {
    ctrl:   SearchControl,
    worker: ^thread.Thread,
}

search_worker :: proc(job: SearchJob) {
    check("go", job.engine.uci_go)

    best, ponder := job.engine.uci_go(job.engine.data, job.params, job.ctrl)
    if !job.params.perft {
        fmt.printfln("bestmove %s", chess.move_to_string(best))
    }
}

start_search :: proc(engine: ^Engine, params: GoParams, s: ^SearchState) {
    stop_search(s)
    sync.atomic_store_explicit(&s.ctrl.stop, false, .Relaxed)
    job := new(SearchJob)
    job^ = {engine, params, &s.ctrl}
    s.worker = thread.create_and_start_with_data(job, auto_cast search_worker)
}

stop_search :: proc(s: ^SearchState) {
    if s.worker != nil {
        request_stop(&s^.ctrl)
        thread.join(s.worker)
        thread.destroy(s.worker)
        s.worker = nil
    }
}

/* == EXISTENCE HELPERS == */

check :: proc(proc_name: string, procedure: $P) where intrinsics.type_is_proc(P) {
    if procedure == nil do fmt.panicf("PANIC! no engine procedure '%v' defined", proc_name)
}

check_opt :: proc(proc_name: string, procedure: $P) -> (defined: bool) where intrinsics.type_is_proc(P) {
    if procedure == nil {
        fmt.printfln("info string no engine functionality '%v' ", proc_name)
        return false
    }
    return true
}

/* == RAWPTR WRAPPERS == */

init :: proc(engine: ^Engine) {
    check("init", engine.init)
    engine.data = engine.init()
}

clean_up :: proc(engine: ^Engine) {
    if engine.clean_up == nil do return // optionally defined
    engine.clean_up(engine.data)
}

uci_handshake :: proc(engine: ^Engine) -> (author, id: string) {
    check("identify", engine.uci_go)
    return engine.uci_handshake(engine.data)
}

uci_new_game :: proc(engine: ^Engine) {
    check("new_game", engine.uci_go)
    engine.uci_new_game(engine.data)
}

uci_position :: proc(engine: ^Engine, starting_pos: chess.Board, moves: []chess.Move) {
    check("position", engine.uci_go)
    engine.uci_position(engine.data, starting_pos, moves)
}
