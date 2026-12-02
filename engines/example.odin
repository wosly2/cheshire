package engines

import "../chess"
import "../uci"

EXAMPLE_ENGINE :: uci.Engine {
    init          = example_init,
    uci_go        = example_go,
    uci_handshake = example_identify,
    uci_position  = example_position,
}

ExampleEngineData :: struct {
    board: chess.Board,
}

example_identify :: proc(engine: rawptr) -> (author, id: string) {
    return "sawyerjackson", "example"
}

example_init :: proc() -> rawptr {
    data := new(ExampleEngineData)
    data.board = chess.parse_fen(chess.STARTING_FEN) or_else chess.Board{}

    return data
}

example_go :: proc(
    engine: rawptr,
    params: uci.GoParams,
    ctrl: ^uci.SearchControl,
) -> (
    best_move: chess.Move,
    ponder: chess.Move,
) {
    if params.infinite do for !uci.stop_requested(ctrl) {}
    return
}

example_position :: proc(engine_data: rawptr, starting_pos: chess.Board, moves: []chess.Move) {

}
