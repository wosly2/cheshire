package manager

import "core:fmt"
import "core:math/rand"
import rl "vendor:raylib"

import "../chess"
import "../uci"
import "../uci_builder"

WIDTH :: SQUARE_LEN * 14
HEIGHT :: SQUARE_LEN * 10
BOARD_X :: (WIDTH / 2) - (SQUARE_LEN * 4)
BOARD_Y :: (HEIGHT / 2) - (SQUARE_LEN * 4)
BG_TINT :: rl.Color{170, 160, 150, 255}

Phase :: enum {
    Selecting,
    Awaiting_Promotion,
    Move_Ready,
    Gamover,
}

GamoverStates :: enum {
    WhiteCheckmates,
    BlackCheckmates,
    WhiteWinsTime,
    BlackWinsTime,
    WhiteResigns,
    BlackResigns,
    Draw,
}

PlayerType :: enum {
    Human,
    Computer,
}

Game :: struct {
    board:        chess.Board,
    player_color: chess.Color,
    white:        PlayerType,
    black:        PlayerType,
    white_engine: uci.Engine,
    black_engine: uci.Engine,
    phase:        Phase,
    pending_move: chess.Move,
    selection:    SelectionState,
    prev_coord:   Maybe(chess.Coord),
    moves:        []chess.Move, // highlighted moves for the selected piece
    gamover:      Maybe(GamoverStates),
}

Assets :: struct {
    piece_symbols: PieceSymbols,
    bg_tex:        rl.Texture2D,
}

main :: proc() {
    defer free_all(context.temp_allocator)

    rl.InitWindow(WIDTH, HEIGHT, "chess")
    defer rl.CloseWindow()
    rl.SetTargetFPS(0)

    assets := Assets {
        piece_symbols = default_piece_symbols(),
        bg_tex        = rl.LoadTexture("assets/wood_seamless.png"),
    }
    rl.SetTextureWrap(assets.bg_tex, .REPEAT)

    game := Game {
        board        = chess.parse_fen(chess.KIWIPETE_FEN) or_else panic("aaah!!!"),
        player_color = .White,
        white        = .Human,
        black        = .Computer,
        black_engine = uci_builder.engines["random"],
    }

    init(&game)

    for !rl.WindowShouldClose() {
        update(&game)

        rl.BeginDrawing()
        draw(&game, assets)
        rl.EndDrawing()
    }
}

init :: proc(g: ^Game) {
    if g.black == .Computer {
        uci.init(&g.black_engine)
    }

    if g.white == .Computer {
        uci.init(&g.white_engine)
    }
}

is_computer_turn :: proc(g: Game) -> bool {
    player := g.white if g.player_color == .White else g.black
    return player == .Computer
}

update :: proc(g: ^Game) {
    #partial switch g.phase {
    case .Selecting: if is_computer_turn(g^) {
                play_computer_move(g)
            } else {
                update_selection(g)
            }
    case .Move_Ready: play_pending_move(g)
    }
}

update_selection :: proc(g: ^Game) {
    result := update_selection_state(
        &g.selection,
        g.board,
        BOARD_X,
        BOARD_Y,
        rl.GetMousePosition(),
        g.player_color,
        read_as = .White,
    )

    if move, ok := result.(chess.Move); ok {
        g.pending_move = move
        g.phase = .Awaiting_Promotion if chess.pawn_is_promoted(g.board, move) else .Move_Ready
    }

    refresh_highlighted_moves(g)
    g.prev_coord = g.selection.coord
}

refresh_highlighted_moves :: proc(g: ^Game) {
    sel := g.selection
    if !(sel.is_selected || sel.is_dragging) {
        g.moves = {}
        return
    }
    if sel.coord != g.prev_coord {
        if coord, ok := sel.coord.?; ok {
            g.moves = chess.gen_moves(g.board, coord)[:]
        }
    }
}

play_pending_move :: proc(g: ^Game) {
    chess.make_checked(&g.board, g.pending_move)

    g.player_color = .Black if chess.BoardFlag.BlackToMove in g.board.flags else .White

    candidates := chess.move_candidates(g.board, g.player_color)

    if len(candidates) == 0 {
        fmt.println("player got checkmated")

        g.phase = .Gamover
        if chess.king_is_in_check(g.board, chess.opposite(g.player_color)) {
            g.gamover = .WhiteCheckmates if g.player_color == .Black else .BlackCheckmates
        } else {
            g.gamover = .Draw
        }
    } else {
        g.phase = .Selecting
    }
}

get_computer_move :: proc(g: ^Game) -> chess.Move {
    // TODO: update this to match the UCI standards!

    // if g.player_color == .Black {
    //     return uci.go(&g.black_engine, g.board, 5)
    // }
    // return uci.go(&g.white_engine, g.board, 5)

    return chess.NO_MOVE
}

play_computer_move :: proc(g: ^Game) {
    move := get_computer_move(g)

    if move != chess.NO_MOVE {
        g.moves = {}
        g.pending_move = move
        g.phase = .Move_Ready
    }
}

draw :: proc(g: ^Game, a: Assets) {
    rl.DrawTexturePro(
        a.bg_tex,
        rl.Rectangle{0, 0, WIDTH, HEIGHT},
        rl.Rectangle{0, 0, WIDTH, HEIGHT},
        rl.Vector2{0, 0},
        0,
        BG_TINT,
    )

    #partial switch g.phase {
    case .Gamover: draw_game_gameover(g, a)
    case: draw_game_normal(g, a)
    }
}

draw_game_gameover :: proc(g: ^Game, a: Assets) {
    draw_full_board(
        g.board,
        BOARD_X,
        BOARD_Y,
        rl.GetMousePosition(),
        g.moves,
        a.piece_symbols,
        as = .White,
        selection = g.selection,
    )

    rl.DrawText("Game over!", 10, 10, 30, FONT_COLOR)
}

draw_game_normal :: proc(g: ^Game, a: Assets) {
    draw_full_board(
        g.board,
        BOARD_X,
        BOARD_Y,
        rl.GetMousePosition(),
        g.moves,
        a.piece_symbols,
        as = .White,
        selection = g.selection,
    )

    if g.phase == .Awaiting_Promotion {
        choice := draw_and_check_promotion_selections(0, 0, a.piece_symbols, g.player_color)
        if type, ok := choice.(chess.PieceType); ok {
            g.pending_move.promote = chess.Piece {
                type  = type,
                color = g.player_color,
            }
            g.phase = .Move_Ready
        }
    }
}
