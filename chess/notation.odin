package chess

import "core:strconv"
import "core:strings"
import "core:unicode"
import "core:unicode/utf8"

SENTINEL_RUNE :: ' '

// Note: `piece_to_rune` returns `SENTINEL_RUNE` when it recieves a `.None` type `Piece`
piece_to_rune :: proc(piece: Piece) -> rune {
    r: rune
    switch piece.type {
    case .None: r = SENTINEL_RUNE
    case .King: r = 'K'
    case .Queen: r = 'Q'
    case .Rook: r = 'R'
    case .Bishop: r = 'B'
    case .Knight: r = 'N'
    case .Pawn: r = 'P'
    }

    if piece.color == .Black {
        r = unicode.to_lower(r)
    }

    return r
}

// Note: `rune_to_piece` returns a piece with a type of `.None` when `r` matches no `PieceType`
rune_to_piece :: proc(r: rune) -> Piece {
    piece_type: PieceType
    upper := unicode.to_upper(r)
    switch upper {
    case 'K': piece_type = .King
    case 'Q': piece_type = .Queen
    case 'R': piece_type = .Rook
    case 'B': piece_type = .Bishop
    case 'N': piece_type = .Knight
    case 'P': piece_type = .Pawn
    }

    return Piece{type = piece_type, color = (.White if r == upper else .Black)}
}

some_piece :: proc(p: Piece) -> (Piece, bool) {
    return p, p.type != .None
}

// Note: `file_to_rune` returns `SENTINEL_RUNE` when `file` is not in [0,8)
rank_to_rune :: proc(file: int) -> rune {
    if 0 <= file && file < 8 {
        return rune('1' + file)
    }

    return SENTINEL_RUNE
}

// Note: `file_to_rune` returns `SENTINEL_RUNE` when `file` is not in [a,h)
file_to_rune :: proc(file: int) -> rune {
    if 0 <= file && file < 8 {
        return rune('a' + file)
    }

    return SENTINEL_RUNE
}

// Note: `rune_to_file` returns `-1` when `r` is not a rune `'a'` through `'h'`
rune_to_file :: proc(r: rune) -> int {
    r := unicode.to_lower(r)

    if 'a' <= r && r <= 'h' {
        return int(r - 'a')
    }

    return -1
}

// Note: `rune_to_rank` returns `-1` when `r` is not a rune `'1'` through `'8'`
rune_to_rank :: proc(r: rune) -> int {
    if '1' <= r && r <= '8' {
        return int(r - '1')
    }

    return -1
}

positive :: proc(i: int) -> (int, bool) {
    return i, i >= 0
}

read_coord :: proc(str: string) -> (coord: Coord, ok: bool) {
    if strings.rune_count(str) != 2 {return}
    file, rank: int
    for r, i in str {
        switch i {
        case 0: file = rune_to_file(r)
        case 1: rank = rune_to_rank(r)
        }
    }
    if file > 0 && rank > 0 {
        return rf(uint(file), uint(rank)), true
    }
    return
}

coord_to_runes :: proc(crd: Coord) -> [2]rune {
    file, rank := file_rank(crd)
    return {file_to_rune(file), rank_to_rune(rank)}
}

coord_to_string :: proc(crd: Coord) -> string {
    arr := coord_to_runes(crd)
    return utf8.runes_to_string(arr[:], allocator = context.temp_allocator)
}

move_to_runes :: proc(move: Move) -> (runes: [5]rune, len: uint) {
    if move == NO_MOVE do return {'0', '0', '0', '0', 0}, 4

    from := coord_to_runes(move.from)
    to := coord_to_runes(move.to)

    runes[0] = from[0]
    runes[1] = from[1]
    runes[2] = to[0]
    runes[3] = to[1]

    len = 4
    if promote, ok := move.promote.?; ok {
        len = 5
        // we want it to be black to get the lowercase letter which conforms to UCI specs
        runes[4] = piece_to_rune(Piece{type = promote, color = .Black})
    }

    return
}

move_to_string :: proc(move: Move) -> string {
    arr, len := move_to_runes(move)
    return utf8.runes_to_string(arr[:len], allocator = context.temp_allocator)
}

parse_move :: proc(s: string) -> (move: Move, ok: bool) {
    rune_count := strings.rune_count(s)
    if !(rune_count == 4 || rune_count == 5) do return

    from_file, from_rank, to_file, to_rank: int

    for r, i in s do switch i {
    case 0: from_file = positive(rune_to_file(r)) or_return
    case 1: from_rank = positive(rune_to_rank(r)) or_return
    case 2: to_file = positive(rune_to_file(r)) or_return
    case 3: to_rank = positive(rune_to_rank(r)) or_return
    case 4: if piece, pok := some_piece(rune_to_piece(r)); pok {move.promote = piece.type} else do return
    }

    move.from = coord(from_file, from_rank) or_return
    move.to = coord(to_file, to_rank) or_return

    return move, true
}

STARTING_FEN :: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
KIWIPETE_FEN :: "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq -"

parse_fen :: proc(fen: string) -> (board: Board, ok: bool) {
    sections := strings.split(fen, " ", context.temp_allocator)
    pieces, active, castle, enpass, hfmove, flmove: string

    if len(sections) != 4 && len(sections) != 6 {
        return {}, false
    }

    pieces, active, castle, enpass = sections[0], sections[1], sections[2], sections[3]

    if len(sections) == 6 {
        hfmove, flmove = sections[4], sections[5]
    }


    // Parse piece positions

    ranks := strings.split(pieces, "/", context.temp_allocator)
    square: int
    #reverse for rank in ranks {
        for char in rank {
            // determine if it is a digit so we can add blanks
            if '1' <= char && char <= '8' {
                n_blanks := int(char - '0')
                if square + n_blanks > 64 {return}     // ensure not too far

                for _ in 0 ..< n_blanks {board.pieces[square] = {}; square += 1}
            } else {
                // must be a piece instead
                if square >= 64 {return}     // ensure not too far
                piece := rune_to_piece(char)

                if piece.type != .None {board.pieces[square] = piece; square += 1} else {return}
            }
        }

        if square % 8 != 0 {return}     // ensure each rank has 8 after last rank
    }

    // Parse active color
    switch active {
    case "-": break
    case "w": break
    case "b": board.flags += {.BlackToMove}
    case: return
    }

    // Parse castling
    if castle != "-" {
        for r in castle {
            switch r {
            case 'Q': board.flags += {.WhiteQueensideCastle}
            case 'K': board.flags += {.WhiteKingsideCastle}
            case 'q': board.flags += {.BlackQueensideCastle}
            case 'k': board.flags += {.BlackKingsideCastle}
            case: return
            }
        }
    }

    // Parse en passant target
    if enpass != "-" {
        target := read_coord(enpass) or_return
        board.en_passant = target
    }

    // Parse halfmoves and fullmoves
    if len(sections) == 6 {
        board.halfmoves = u16(strconv.parse_u64(hfmove) or_else 0)
        board.fullmoves = u16(strconv.parse_u64(flmove) or_else 0)
    } else {
        board.halfmoves = 0
        board.fullmoves = 1
    }

    return board, true
}
