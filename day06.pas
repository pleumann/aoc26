program Day06;

{$m 2048}

{$i layer2.pas}
{$i advent.pas}

const
  stInvalid = 0;    (* Not a piece, or part of a finished ring *)
  stValid   = 1;    (* Not visited yet *)
  stDone    = 2;    (* Visited in the current ring, still counts as valid *)

  InputFile = '../day06.txt';

type
  TPiece = record
    Info: Byte;                 (* Bits 0..2: edge count, bits 3..4: state *)
    Edges: array[0..3] of Integer;
  end;

var
  Pieces: array[0..2026] of TPiece;
  PieceCount, Found: Integer;
  MaxPiece: Integer;

  Puzzle: array[0..40, 0..40] of Integer;

procedure Error(Msg: String);
begin
  Halt(1);
end;

(* Number of edges of piece I. *)
function EdgeCount(I: Integer): Byte;
begin
  EdgeCount := Pieces[I].Info and 7;
end;

(* State of piece I (stInvalid, stValid or stDone). *)
function State(I: Integer): Byte;
begin
  State := Pieces[I].Info shr 3;
end;

procedure SetState(I: Integer; S: Byte);
begin
  Pieces[I].Info := (Pieces[I].Info and 7) or (S shl 3);
end;

function HasEdge(Orig, Dest: Integer): Boolean;
var
  I: Byte;
begin
  for I := 0 to EdgeCount(Orig) - 1 do
    if Pieces[Orig].Edges[I] = Dest then Exit(True);

  HasEdge := False;
end;

(* The edge count is in the low bits and never exceeds 4, so Inc and Dec
   on Info change it without touching the state. *)
procedure AddEdge(Orig, Dest: Integer);
begin
  with Pieces[Orig] do
  begin
    Edges[Info and 7] := Dest;
    Inc(Info);
  end;
end;

procedure RemoveEdge(Orig, Dest: Integer);
var
  I: Byte;
begin
  with Pieces[Orig] do
    for I := 0 to (Info and 7) - 1 do
      if Edges[I] = Dest then
      begin
        Dec(Info);
        Edges[I] := Edges[Info and 7];
        Edges[Info and 7] := 0;
        Exit;
      end;
end;

procedure RemovePiece(P: Integer);
begin
  while EdgeCount(P) > 0 do
  begin
    RemoveEdge(Pieces[P].Edges[0], P);
    RemoveEdge(P, Pieces[P].Edges[0]);
  end;
end;

procedure PrintAt(X, Y: Integer; S: String);
begin
  GotoXY(X, Y);
  TextColor(Black);
  TextBackground(White);
  BrightOff;
  Write(S);
end;

(* Reads lines like "123-456,789,1011" without any string parameters
   or temporary strings, to save stack space. *)
procedure Load;
var
  T: Text;
  S: String[32];
  I, J: Integer;
  L, P: Byte;

  (* Reads the number at position P and moves P behind it. *)
  function Number: Integer;
  var
    N: Integer;
  begin
    N := 0;
    while P <= L do
    begin
      if (S[P] < '0') or (S[P] > '9') then Break;
      N := N * 10 + Ord(S[P]) - 48;
      Inc(P);
    end;
    Number := N;
  end;

begin
  OpenInput(T, InputFile);

  PrintAt(22, 4, 'Tiles: ');

  while not Eof(T) do
  begin
    ReadLn(T, S);
    L := Length(S);

    if L = 0 then Continue;

    P := 1;
    I := Number;
    if (P > L) or (S[P] <> '-') then Error('Missing ''-''');

    repeat
      Inc(P);               (* Skip '-' or ',' *)
      J := Number;

      if not HasEdge(I, J) then
        AddEdge(I, J);
      if not HasEdge(J, I) then
        AddEdge(J, I);

      if State(I) = stInvalid then
      begin
        SetState(I, stValid);
        Inc(PieceCount);
      end;

      if State(J) = stInvalid then
      begin
        SetState(J, stValid);
        Inc(PieceCount);
      end;

      if I > MaxPiece then
        MaxPiece := I;
      if J > MaxPiece then
        MaxPiece := J;

    until P > L;

    if CounterDue then ShowCounter(29, 4, 4, PieceCount);
  end;

  ShowCounter(29, 4, 4, PieceCount);

  Close(T);
end;

(* Paints the four sides of the "pyramid" under the snake, split at the
   diagonals, in the colors of the title stripes: top = snake goes right
   (red), right = down (yellow), bottom = left (green), left = up (cyan).
   The borders go through the bends of the snake (which runs at 4n+2,
   leaving a 2 pixel margin all around): x + y = S - 1 top right and
   bottom left, y = x bottom right, and
   y = x + 3 top left, where the snake steps into the next ring. *)
procedure DrawPyramid;
const
  OX = 0;
  OY = 14;
var
  S, Y, A, B: Integer;

  procedure Span(X1, X2, Color: Integer);
  begin
    if X1 <= X2 then
    begin
      TextColor(Color);
      Plot(OX + X1, OY + Y);
      Draw(X2 - X1, 0);
    end;
  end;

begin
  S := 4 * Round(Sqrt(PieceCount)) + 1;

  BrightOn;

  for Y := 0 to S - 1 do
  begin
    (* Left of the anti-diagonal: cyan, then red from y = x + 3 on. *)
    A := S - 1 - Y;

    B := Y - 4;
    if B > A - 1 then B := A - 1;
    Span(0, B, Cyan);

    (* Just below the center, a single pixel is left between cyan and
       the anti-diagonal. It belongs to the green side. *)
    B := Y - 3;
    if B < 0 then B := 0;
    if 2 * Y < S then
      Span(B, A - 1, Red)
    else
      Span(B, A - 1, Green);

    (* Right of it: green, then yellow from y = x on. *)
    B := Y;
    if B > S - 1 then B := S - 1;
    Span(A, B, Green);

    B := Y + 1;
    if B < A then B := A;
    Span(B, S - 1, Yellow);
  end;

  BrightOff;
  TextColor(Black);
end;

procedure FindFrame;
var
  Corner, Before, Prev, This, Next, I, J, K: Integer;
  R, X, Y, DX, DY, T, PX, PY: Integer;

  function ValidEdgeCount(I: Integer): Integer;
  var
    J, K: Integer;
  begin
    K := 0;

    for J := 0 to EdgeCount(I) - 1 do
      if State(Pieces[I].Edges[J]) <> stInvalid then Inc(K);

    ValidEdgeCount := K;
  end;

begin
  PrintAt(22, 5, 'Done : ');

  (* The first corner is any piece with exactly 2 neighbors. *)
  Corner := 0;
  while (State(Corner) = stInvalid) or (EdgeCount(Corner) <> 2) do
    Inc(Corner);

  Before := -1;
  Prev := -1;
  R := 0;

  while Corner >= 0 do
  begin
    //WriteLn('Corner is ', Corner);
    K := 0;

    (* Ring R starts at the top left corner R/R and goes right first. *)
    X := R;
    Y := R;
    DX := 1;
    DY := 0;

    (* Walk around the ring. Only previous rings are invalid, so the
       ring's pieces have < 4 valid neighbors, the inner ones have 4. *)
    This := Corner;
    repeat
      SetState(This, stDone);
      Puzzle[Y, X] := This;

      Inc(Found);
      if CounterDue then ShowCounter(29, 5, 4, Found);

      (* Draw the snake: a line from the last piece to this one. *)
      PX := 4 * X + 2;
      PY := 14 + 4 * Y + 2;
      if Prev < 0 then
        Plot(PX, PY)
      else
        Draw(PX - L2X, PY - L2Y);

      Inc(K);
      CheckBreak;

      (* Turn clockwise at every corner except the start corner. *)
      if (This <> Corner) and (ValidEdgeCount(This) = 2) then
      begin
        T := DX;
        DX := -DY;
        DY := T;
      end;

      X := X + DX;
      Y := Y + DY;

      (* At the corner there are two candidates. To keep the direction
         of the spiral, skip the one next to the second to last piece
         of the previous ring. *)
      Next := -1;
      for I := 0 to EdgeCount(This) - 1 do
      begin
        J := Pieces[This].Edges[I];
        if (State(J) = stValid) and
           (ValidEdgeCount(J) < 4) then
          if (This <> Corner) or (Before < 0) or not HasEdge(J, Before) then
            Next := J;
      end;

      Before := Prev;
      Prev := This;
      This := Next;
    until This < 0;

    if K = 1 then
    begin
        PrintAt(1, 24, 'Part 1: '); Write(Prev:4);

    end;
    //  WriteLn('Center is ', Prev)
    //else
    //  WriteLn('Ring has ', K, ' pieces');

    (* Only now remove the whole ring. *)
    for I := 0 to MaxPiece do
      if State(I) = stDone then
        SetState(I, stInvalid);

    (* The walk ends next to the start corner. Its only valid neighbor
       left is the next ring's corner (or the center). *)
    Corner := -1;
    for I := 0 to EdgeCount(Prev) - 1 do
    begin
      J := Pieces[Prev].Edges[I];
      if State(J) <> stInvalid then
        Corner := J;
    end;

    Inc(R);
  end;

  ShowCounter(29, 5, 4, Found);
end;

procedure PrintPuzzle;
var
  Size, Width, X, Y: Integer;
  S: String[8];
begin
  Size := Round(Sqrt(PieceCount));

  (* Column width: digits of the largest piece plus one space. *)
  Str(MaxPiece, S);
  Width := Length(S) + 1;

  for Y := 0 to Size - 1 do
  begin
    for X := 0 to Size - 1 do
      Write(Puzzle[Y, X]:Width);
    WriteLn;
  end;
end;

(* Finds piece P in the puzzle. X and Y are -1 if it isn't there. *)
procedure FindPiece(P: Integer; var X, Y: Integer);
var
  Size, I, J: Integer;
begin
  Size := Round(Sqrt(PieceCount));

  for I := 0 to Size - 1 do
    for J := 0 to Size - 1 do
      if Puzzle[I, J] = P then
      begin
        X := J;
        Y := I;
        Exit;
      end;

  Halt;
end;

(* Mirrors the puzzle horizontally (left <-> right). *)
procedure MirrorPuzzle;
var
  Size, X, Y, T: Integer;
begin
  Size := Round(Sqrt(PieceCount));

  for Y := 0 to Size - 1 do
    for X := 0 to Size div 2 - 1 do
    begin
      T := Puzzle[Y, X];
      Puzzle[Y, X] := Puzzle[Y, Size - 1 - X];
      Puzzle[Y, Size - 1 - X] := T;
    end;
end;

(* Rotates the puzzle by 90 degrees clockwise, in place, by moving four
   pieces at a time: left -> top -> right -> bottom -> left. *)
procedure RotatePuzzle;
var
  Size, L, I, J, T: Integer;
begin
  Size := Round(Sqrt(PieceCount));
  L := Size - 1;

  for I := 0 to Size div 2 - 1 do
    for J := I to L - 1 - I do
    begin
      T := Puzzle[I, J];
      Puzzle[I, J] := Puzzle[L - J, I];
      Puzzle[L - J, I] := Puzzle[L - I, L - J];
      Puzzle[L - I, L - J] := Puzzle[J, L - I];
      Puzzle[J, L - I] := T;
    end;
end;

//The light with ID 1 goes at coordinates 47,30.
//The light with ID 2 goes at coordinates 29,59.
//The light with ID 3 goes at coordinates 56,35.

(* Draws the puzzle as a graph in the current color. Each piece is a
   3x3 box (center left empty) on a 4 pixel grid starting at 16/0, so the
   whole graph covers 16..178 x 0..162. A pixel in the gap between two
   boxes shows an edge. *)
procedure DrawPuzzle;
const
  OX = 16;
  OY = 0;
var
  Size, X, Y, PX, PY: Integer;
begin
  Size := Round(Sqrt(PieceCount));

  for Y := 0 to Size - 1 do
    for X := 0 to Size - 1 do
    begin
      PX := OX + X * 4;
      PY := OY + Y * 4;

      Rect(PX, PY, PX + 2, PY + 2, False);

      if X < Size - 1 then
        if HasEdge(Puzzle[Y, X], Puzzle[Y, X + 1]) then
          Plot(PX + 3, PY + 1);

      if Y < Size - 1 then
        if HasEdge(Puzzle[Y, X], Puzzle[Y + 1, X]) then
          Plot(PX + 1, PY + 3);
    end;
end;

procedure FindOrientation;
var
  X1, X2, X3, Y1, Y2, Y3, X2026, Y2026, R, M: Integer;
begin
  for R := 1 to 4 do
  begin
    RotatePuzzle;

    PrintAt(22, 8, 'Turn : '); Write((R * 90) mod 360:4);

    for M := 1 to 2 do
    begin
      MirrorPuzzle;

      PrintAt(22, 9, 'Flip : '); if (M = 1) then Write(' Yes') else Write('  No');

        FindPiece(1, X1, Y1);
        FindPiece(2, X2, Y2);
        FindPiece(3, X3, Y3);

        PrintAt(22, 11, 'X1   : '); Write(X1:4);
        PrintAt(22, 12, 'Y1   : '); Write(Y1:4);

        PrintAt(22, 14, 'X2   : '); Write(X2:4);
        PrintAt(22, 15, 'Y2   : '); Write(Y2:4);

        PrintAt(22, 17, 'X3   : '); Write(X3:4);
        PrintAt(22, 18, 'Y3   : '); Write(Y3:4);

        if X2 - X1 = 29 - 47 then
            if Y2 - Y1 = 59 - 30 then
            if X3 - X1 = 56 - 47 then
                if Y3 - Y1 = 35 - 30 then
                if X3 - X2 = 56 - 29 then
                    if Y3 - Y2 = 35 - 59 then
                    begin

                    FindPiece(2026, X2026, Y2026);

                    PrintAt(22, 20, 'X2026: '); Write(X2026:4);
                    PrintAt(22, 21, 'Y2026: '); Write(Y2026:4);

                    //ShowPos(15, 4, X2026, Y2026);
                    PrintAt(17, 24, 'Part 2: ');
                    Write(X2026 - X1 + 47:2, ',', Y2026 - Y1 + 30:2);

                    Exit;
                    end;
    end;
  end;
end;

var
  S: String[10];
  R: Real;

begin
  SetCpuSpeed(3);
  L2Init;
  ClrScr;
  Title('AoC 2026.06');
  R := Frames;
  Load;
  DrawPyramid;
  //DrawPuzzle;
  //Dump;
  FindFrame;
  //PrintPuzzle;

  FindOrientation;
  R := (Frames - R) / 50;
  Str(R:0:2, S);
  Title('AoC 2026.06 [' + S + 's]');
  ReadKey;
end.
