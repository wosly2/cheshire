package chess

import "core:slice"
Piece :: bit_field u8 {
    type:  PieceType | 3,
    color: Color     | 1,
}

Coord :: distinct u8

// checks if the coordinate is possible and returns a Coord u8
coord :: proc(file, rank: int) -> (Coord, bool) {
    if file < 0 || 7 < file || rank < 0 || 7 < rank {
        return 0, false
    } else {
        return Coord(rank * 8 + file), true
    }
}

file_rank :: proc(crd: Coord) -> (int, int) {
    return int(crd % 8), int(crd / 8)
}

Move :: struct {
    from:    Coord,
    to:      Coord,
    promote: Maybe(PieceType),
}

NO_MOVE :: Move{}

Board :: struct {
    pieces:     [64]Piece,
    en_passant: Maybe(Coord),
    halfmoves:  u16,
    fullmoves:  u16,
    flags:      bit_set[BoardFlag],
}

BoardFlag :: enum {
    BlackToMove, // White-to-move is assumed otherwise
    WhiteKingsideCastle,
    WhiteQueensideCastle,
    BlackKingsideCastle,
    BlackQueensideCastle,
}

PieceType :: enum u8 {
    None,
    King,
    Queen,
    Rook,
    Bishop,
    Knight,
    Pawn,
}

Color :: enum u8 {
    Black,
    White,
}

color_to_move :: proc(board: Board) -> Color {
    return .Black if .BlackToMove in board.flags else .White
}

opposite :: #force_inline proc(color: Color) -> Color {
    return .Black if color == .White else .White
}

pw :: #force_inline proc(t: PieceType) -> Piece {return Piece{type = t, color = .White}}
pb :: #force_inline proc(t: PieceType) -> Piece {return Piece{type = t, color = .Black}}
p :: #force_inline proc(c: Color) -> Piece {return Piece{type = .Pawn, color = c}}
rf :: #force_inline proc(file, rank: uint) -> Coord {return Coord(rank * 8 + file)}

BitBoard :: distinct u64

set_bit :: proc(board: ^BitBoard, idx: uint, value: bool) {
    if idx >= 64 {panic("BitBoard indexed past 63")}
    if value {board^ |= 1 << idx} else {board^ &= ~(1 << idx)}
}

get_bit :: proc(board: BitBoard, idx: uint) -> bool {
    if idx >= 64 {panic("BitBoard indexed past 63")}
    return (board >> idx) & 1 == 1
}

cond_bitboard :: proc(board: Board, cond: proc(_: Piece) -> bool) -> (bboard: BitBoard) {
    for i in 0 ..< 64 {
        p := board.pieces[i]
        if cond(p) {set_bit(&bboard, uint(i), true)}
    }
    return
}

// Rank range constants
RR_0_L, RR_0_H :: 0 * 8, 0 * 8 + 7
RR_1_L, RR_1_H :: 1 * 8, 1 * 8 + 7
RR_2_L, RR_2_H :: 2 * 8, 2 * 8 + 7
RR_3_L, RR_3_H :: 3 * 8, 3 * 8 + 7
RR_4_L, RR_4_H :: 4 * 8, 4 * 8 + 7
RR_5_L, RR_5_H :: 5 * 8, 5 * 8 + 7
RR_6_L, RR_6_H :: 6 * 8, 6 * 8 + 7
RR_7_L, RR_7_H :: 7 * 8, 7 * 8 + 7

// Move translation constants
R_UP_F_DN :: 7
R_UP :: 8
R_UP_F_UP :: 9
F_DN :: -1
F_UP :: 1
R_DN_F_DN :: -9
R_DN :: -8
R_DN_F_UP :: -7

make_unchecked_copy :: proc(board: Board, move: Move) -> Board {
    trial := board
    make_unchecked(&trial, move)
    return trial
}

make_unchecked :: proc(board: ^Board, move: Move) {
    piece_moved, piece_taken := board.pieces[move.from], board.pieces[move.to]

    // -- make our move! --

    // note that we don't
    // care if the move is
    // _technically_ illegal
    // for this position.

    // dont forget en passant, but if it doesn't exist make sure it's not where we're going :|
    en_passant_value := board.en_passant.(Coord) or_else move.to + 1

    // if castling
    castling := is_castling(board^, move)
    if castling != .None {
        rook: Coord
        side: int

        #partial switch castling {
        case .WhiteQueenside: rook, side = 0, 1
        case .WhiteKingside: rook, side = 7, -1
        case .BlackQueenside: rook, side = 56, 1
        case .BlackKingside: rook, side = 63, -1
        }

        board.pieces[rook] = {}
        board.pieces[move.from] = {}
        board.pieces[move.to] = piece_moved
        board.pieces[Coord(int(move.to) + side)] = Piece {
            type  = .Rook,
            color = (.White if piece_moved.color == .White else .Black),
        }

        // if en-passanting
    } else if piece_moved.color == (.Black if BoardFlag.BlackToMove in board.flags else .White) &&
       piece_moved.type == .Pawn &&
       board.en_passant != nil &&
       move.to == en_passant_value {
        board.pieces[move.to] = piece_moved
        board.pieces[move.from] = {}
        board.pieces[Coord(int(en_passant_value) + (R_DN if piece_moved.color == .White else R_UP))] = {}

        // otherwise
    } else {
        piece_to_place := piece_moved
        if promote_type, ok := move.promote.?; ok do piece_to_place = Piece {
            type  = promote_type,
            color = piece_moved.color,
        }

        board.pieces[move.to] = piece_to_place
        board.pieces[move.from] = {}
    }

    // -- move done! --

    // update move counts

    board.halfmoves += 1
    if piece_moved.type == .Pawn || piece_taken.type != .None {board.halfmoves = 0}

    if BoardFlag.BlackToMove in board.flags {
        board.flags -= {.BlackToMove}

        board.fullmoves += 1
    } else {
        board.flags += {.BlackToMove}
    }

    // determine castling status
    if piece_moved.type == .King {
        board.flags -=
            ({.WhiteQueensideCastle, .WhiteKingsideCastle} if piece_moved.color == .White else {.BlackQueensideCastle, .BlackKingsideCastle})
    }

    if move.to == 56 || move.from == 56 {board.flags -= {.BlackQueensideCastle}}
    if move.to == 63 || move.from == 63 {board.flags -= {.BlackKingsideCastle}}
    if move.to == 0 || move.from == 0 {board.flags -= {.WhiteQueensideCastle}}
    if move.to == 7 || move.from == 7 {board.flags -= {.WhiteKingsideCastle}}

    // recalc en passant
    board.en_passant = nil
    if piece_moved.type == .Pawn {
        diff := int(move.to) - int(move.from)
        if diff == 2 * R_UP || diff == 2 * R_DN {
            board.en_passant = Coord(int(move.from) + diff / 2)
        }
    }
}

make_checked :: proc(board: ^Board, move: Move) -> bool {
    moves := gen_moves(board^, move.from)[:]

    if slice.contains(moves, move) {
        make_unchecked(board, move)
        return true
    }

    free_all(context.temp_allocator)

    return false
}
