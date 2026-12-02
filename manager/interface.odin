#+feature dynamic-literals
package manager

import "core:fmt"
import "core:math"
import "core:strings"
import rl "vendor:raylib"

import "../chess"

SQUARE_LEN :: 64

SQUARE_DARK :: rl.Color{122, 148, 90, 255}
SQUARE_LIGHT :: rl.Color{245, 237, 215, 255}
HOVER_OUTLINE :: rl.Color{184, 115, 51, 200}
SELECTION_TINT :: rl.Color{200, 160, 90, 140}
MOVE_TINT :: rl.Color{64, 55, 31, 140}
PIECE_TINT :: rl.Color{52, 36, 24, 255}

FONT_COLOR :: rl.Color{245, 237, 215, 255}
FONT_DIM :: rl.Color{190, 175, 150, 255}
FONT_ACCENT :: rl.Color{214, 160, 96, 255}


file_offset :: proc(file: int) -> int {
    return SQUARE_LEN * file
}

rank_offset :: proc(rank: int, as := chess.Color.White) -> int {
    return SQUARE_LEN * rank if as != .White else 7 * SQUARE_LEN - SQUARE_LEN * rank
}

draw_board :: proc(x, y: int, selection: SelectionState, as := chess.Color.White) {
    for file in 0 ..< 8 {for rank in 0 ..< 8 {
            coord := chess.rf(uint(file), uint(rank))

            is_light := (file + rank) % 2 == 0
            color := SQUARE_LIGHT if is_light else SQUARE_DARK
            pos := [2]i32{i32(x + file_offset(file)), i32(y + rank_offset(rank, as = as))}

            rl.DrawRectangle(pos.x, pos.y, SQUARE_LEN, SQUARE_LEN, SQUARE_LIGHT if is_light else SQUARE_DARK)

            if selection.is_selected && coord == selection.coord {
                rl.DrawRectangle(pos.x, pos.y, SQUARE_LEN, SQUARE_LEN, SELECTION_TINT)
            }

            if selection.is_dragging {
                if coord == selection.mouse {
                    rl.DrawRectangleLinesEx(
                        rl.Rectangle{x = f32(pos.x), y = f32(pos.y), width = SQUARE_LEN, height = SQUARE_LEN},
                        SQUARE_LEN / 12,
                        HOVER_OUTLINE,
                    )
                }
            }
        }}
}

draw_board_moves :: proc(x, y: int, moves: []chess.Move, as := chess.Color.White) {
    for move in moves {
        file, rank := int(move.to % 8), int(move.to / 8)
        pos := rl.Vector2{f32(x + file_offset(file)) + SQUARE_LEN / 2, f32(y + rank_offset(rank, as = as)) + SQUARE_LEN / 2}

        rl.DrawCircleV(pos, SQUARE_LEN / 8, MOVE_TINT)
    }
}

draw_board_coords :: proc(x, y: int, as := chess.Color.White) {
    for file in 0 ..< 8 {
        is_light := (file + (0 if as == .White else 1)) % 2 == 0
        r := strings.clone_to_cstring(fmt.tprintf("%c", chess.file_to_rune(file)), context.temp_allocator)

        rl.DrawText(
            r,
            i32(x + file_offset(file) + SQUARE_LEN - (SQUARE_LEN / 4) - (SQUARE_LEN / 16)),
            i32(y + (SQUARE_LEN * 8) - (SQUARE_LEN / 4) - (SQUARE_LEN / 16)),
            SQUARE_LEN / 4,
            SQUARE_LIGHT if !is_light else SQUARE_DARK,
        )
    }

    for rank in 0 ..< 8 {
        is_light := rank % 2 == 0
        n := strings.clone_to_cstring(fmt.tprintf("%v", rank + 1), context.temp_allocator)

        rl.DrawText(
            n,
            i32(x + SQUARE_LEN / 16),
            i32(y + rank_offset(rank, as = as) + SQUARE_LEN / 16),
            SQUARE_LEN / 4,
            SQUARE_LIGHT if !is_light else SQUARE_DARK,
        )
    }
}

draw_board_piece_runes :: proc(board: chess.Board, x, y: int, as := chess.Color.White) {
    for file in 0 ..< 8 {for rank in 0 ..< 8 {
            is_light := (file + rank) % 2 == 0
            p := board.pieces[8 * rank + file]
            r := strings.clone_to_cstring(fmt.tprintf("%c", chess.piece_to_rune(p)), context.temp_allocator)
            rl.DrawText(
                r,
                i32(x + file_offset(file) + SQUARE_LEN / 4),
                i32(y + rank_offset(rank, as = as) + SQUARE_LEN / 4),
                SQUARE_LEN / 2,
                SQUARE_LIGHT if !is_light else SQUARE_DARK,
            )
        }}
}

PieceSymbols :: struct {
    texture: rl.Texture,
    rects:   map[chess.Piece]rl.Rectangle,
}

draw_piece :: proc(piece: chess.Piece, x, y, size: f32, symbols: PieceSymbols, tint := rl.WHITE) {
    src := symbols.rects[piece]
    dst := rl.Rectangle {
        x      = x,
        y      = y,
        width  = size,
        height = size,
    }
    rl.DrawTexturePro(symbols.texture, src, dst, {0, 0}, 0, tint)
}

draw_and_check_promotion_selections :: proc(x, y: i32, symbols: PieceSymbols, color: chess.Color) -> Maybe(chess.PieceType) {
    selection_types := [4]chess.PieceType{.Queen, .Rook, .Bishop, .Knight}

    mouse := rl.GetMousePosition()
    clicked: Maybe(chess.PieceType)

    for piece_type, i in selection_types {
        is_light := i % 2 == 0
        pos := [2]i32{x + i32(i) * SQUARE_LEN, y}

        rl.DrawRectangle(pos.x, pos.y, SQUARE_LEN, SQUARE_LEN, SQUARE_LIGHT if is_light else SQUARE_DARK)

        rect := rl.Rectangle {
            x      = f32(pos.x),
            y      = f32(pos.y),
            width  = SQUARE_LEN,
            height = SQUARE_LEN,
        }

        is_hovered := rl.CheckCollisionPointRec(mouse, rect)

        if is_hovered {
            rl.DrawRectangleLinesEx(rect, SQUARE_LEN / 12, HOVER_OUTLINE)

            if rl.IsMouseButtonPressed(.LEFT) {
                clicked = piece_type
            }
        }

        draw_piece(chess.Piece{type = piece_type, color = color}, f32(pos.x), f32(pos.y), SQUARE_LEN, symbols, tint = PIECE_TINT)
    }

    return clicked
}

draw_board_pieces :: proc(
    board: chess.Board,
    x, y: int,
    symbols: PieceSymbols,
    selection: SelectionState,
    as := chess.Color.White,
) {
    for file in 0 ..< 8 {for rank in 0 ..< 8 {
            coord := chess.rf(uint(file), uint(rank))

            if selection.is_dragging && coord == selection.coord {continue}

            is_light := (file + rank) % 2 == 0
            p := board.pieces[coord]
            if p.type != .None {
                draw_piece(
                    p,
                    f32(x + file_offset(file)),
                    f32(y + rank_offset(rank, as = as)),
                    SQUARE_LEN,
                    symbols,
                    tint = PIECE_TINT,
                )
            }
        }}
}

draw_full_board :: proc(
    board: chess.Board,
    x, y: int,
    mouse: rl.Vector2,
    moves: []chess.Move,
    symbols: PieceSymbols,
    as := chess.Color.White,
    selection := SelectionState{},
) {
    draw_board(x, y, selection, as = as)
    draw_board_coords(x, y, as = as)
    draw_board_moves(x, y, moves, as = as)
    draw_board_pieces(board, x, y, symbols, selection, as = as)

    if selection.is_dragging {
        #partial switch crd in selection.coord {
        case chess.Coord:
            draw_piece(
                board.pieces[crd],
                mouse.x - SQUARE_LEN / 2,
                mouse.y - SQUARE_LEN / 2,
                SQUARE_LEN,
                symbols,
                tint = PIECE_TINT,
            )
        }
    }
}

SelectionState :: struct {
    is_selected:         bool,
    is_dragging:         bool,
    need_promotion_info: bool,
    promotion_color:     chess.Color,
    coord:               Maybe(chess.Coord),
    mouse:               Maybe(chess.Coord),
}

update_selection_state :: proc(
    selection: ^SelectionState,
    board: chess.Board,
    board_x, board_y: int,
    mouse: rl.Vector2,
    select_as: chess.Color,
    read_as := chess.Color.White,
) -> Maybe(chess.Move) {
    mouse_coord, mouse_on_board := mouse_coord(board_x, board_y, mouse, as = read_as)
    mouse_piece: chess.Piece
    if mouse_on_board {mouse_piece = board.pieces[mouse_coord]}
    can_select_color := mouse_piece.color == select_as

    if rl.IsMouseButtonPressed(.LEFT) {
        if selection.is_selected {
            selection.is_selected = false
            if mouse_coord != selection.coord && mouse_on_board {
                #partial switch crd in selection.coord {
                case chess.Coord:
                    return chess.Move{from = crd, to = mouse_coord}
                }
            }
        } else {
            if mouse_piece.type != .None && can_select_color && mouse_on_board {
                selection.is_selected = true
                selection.coord = mouse_coord
            }
        }
    }

    if rl.IsMouseButtonDown(.LEFT) {
        if mouse_on_board {
            selection.mouse = mouse_coord
        }

        if !selection.is_dragging && mouse_piece.type != .None && can_select_color && mouse_coord == selection.coord {
            selection.is_dragging = true
        }

        if selection.is_dragging && mouse_coord != selection.coord {
            selection.is_selected = false
        }
    } else {
        if selection.is_dragging {
            selection.is_dragging = false
            if mouse_coord != selection.coord && mouse_on_board {
                #partial switch crd in selection.coord {
                case chess.Coord:
                    return chess.Move{from = crd, to = mouse_coord}
                }
            }
        }
    }

    if !(selection.is_selected || selection.is_dragging) {
        selection.coord = nil
    }

    return nil
}

mouse_coord :: proc(board_x, board_y: int, mouse: rl.Vector2, as := chess.Color.White) -> (coord: chess.Coord, on_board: bool) {
    pos := (mouse - {f32(board_x), f32(board_y)}) / SQUARE_LEN
    file, rank := uint(math.floor(pos.x)), uint(math.floor(pos.y))
    if as == .White {rank = 7 - rank}
    return chess.rf(file, rank), (0 <= file && file < 8) && (0 <= rank && rank < 8)
}

default_piece_symbols :: proc() -> PieceSymbols {
    PAD :: 20
    SPRITE :: 100
    SIZE :: SPRITE + 2 * PAD

    X_OFF :: 15
    WHITE_Y :: 1278
    BLACK_Y :: 1430

    return PieceSymbols {
        texture = rl.LoadTexture("assets/chess_symbols.png"),
        rects = {
            chess.pw(.King) = rl.Rectangle{x = (200 * 0) + X_OFF - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.pw(.Queen) = rl.Rectangle{x = (200 * 1) + X_OFF - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.pw(.Rook) = rl.Rectangle{x = (200 * 2) + X_OFF - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.pw(.Bishop) = rl.Rectangle{x = (200 * 3) + X_OFF - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.pw(.Knight) = rl.Rectangle{x = (200 * 4) + X_OFF - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.p(.White) = rl.Rectangle{x = (200 * 5) - PAD, y = WHITE_Y - PAD, width = SIZE, height = SIZE},
            chess.pb(.King) = rl.Rectangle{x = (200 * 0) + X_OFF - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
            chess.pb(.Queen) = rl.Rectangle{x = (200 * 1) + X_OFF - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
            chess.pb(.Rook) = rl.Rectangle{x = (200 * 2) + X_OFF - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
            chess.pb(.Bishop) = rl.Rectangle{x = (200 * 3) + X_OFF - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
            chess.pb(.Knight) = rl.Rectangle{x = (200 * 4) + X_OFF - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
            chess.p(.Black) = rl.Rectangle{x = (200 * 5) - PAD, y = BLACK_Y - PAD, width = SIZE, height = SIZE},
        },
    }
}
