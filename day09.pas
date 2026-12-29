program Day09;

{ Part 1: Every cell has exactly two connections. Where only one piece of
  pipe fits, it is put in (Fix), until nothing changes any more.

  Part 2: There is only one ring. If the two ends of the same path are next
  to each other, connecting them would close it too early. That connection
  gets forbidden (Forbid), and Fix finds new pipes again. Both take turns
  until nothing is open any more. Idea: Token Ring by Melissa O'Neill,
  https://www.cs.hmc.edu/~oneill/doc-2026/day-9/

  Open cells are #0 to #3 in Board: bit 0 = connection to the right is
  forbidden, bit 1 = connection downwards is forbidden. }

{$m 2048}

{$i layer2.pas}
{$i advent.pas}

const
  MapX = 108;          { top left corner of the drawing, 1 pixel per cell }
  MapY = 38;

  LensI = 66;          { Lens: shows 12 x 12 cells from (LensI, LensJ), }
  LensJ = 62;          { each 8 x 8 pixels in size }
  LensX = 5;
  LensY = 83;

  WallColor = 0;
  GivenColor = 1;      { given pipes }
  PassColors: array[0..4] of Byte = (2, 6, 4, 5, 3);      { added in part 1 }
  ForbidColor = 7;                                        { added in part 2 }
  RingColors: array[0..5] of Byte = (2, 6, 4, 5, 1, 3);   { finished ring }

var
  Board: array[0..141, 0..141] of Char;
  Size: Integer;
  Passes: Integer;                   { passes of Fix }
  Rounds: Integer;                   { rounds of Forbid }
  Open: Integer;                     { cells without pipe }
  Total: Integer;                    { all cells except '#' }


procedure Load(FileName: String);
var
  T: Text;
  S: String;
  I: Integer;
begin
  OpenInput(T, FileName);

  while not Eof(T) do
  begin
    ReadLn(T, S);
    if Length(S) <> 0 then
    begin
      Inc(Size);
      Board[Size, 0] := '#';
      Move(S[1], Board[Size, 1], Length(S));
      Board[Size, Length(S) + 1] := '#';
      for I := 1 to Length(S) do
        if S[I] = '.' then Board[Size, I] := #0;
    end;
  end;

  Inc(Size);
  Inc(Size);
  FillChar(Board[0], Size, '#');
  FillChar(Board[Size - 1], Size, '#');

  Close(T);
end;

{ Paints pipe C (or '#' as a block) into the box of 8 x 8 pixels with the
  top left corner (X, Y). }
procedure DrawPipe(C: Char; X, Y: Integer);
begin
  if C = '#' then
    Rect(X, Y, X + 7, Y + 7, True)
  else
  begin
    if C in ['|', 'L', 'J'] then Rect(X + 3, Y, X + 4, Y + 4, True);       { up }
    if C in ['|', '7', 'F'] then Rect(X + 3, Y + 3, X + 4, Y + 7, True);   { down }
    if C in ['-', '7', 'J'] then Rect(X, Y + 3, X + 4, Y + 4, True);       { left }
    if C in ['-', 'F', 'L'] then Rect(X + 3, Y + 3, X + 7, Y + 4, True);   { right }
  end;
end;

{ Paints cell (I, J) in the bright variant of the color Color (0..8). }
procedure DrawCell(I, J, Color: Byte);
begin
  L2SetPixel(MapX + J, MapY + I, L2Bright[Color]);

  if (I >= LensI) and (I < LensI + 12) and (J >= LensJ) and (J < LensJ + 12) then
  begin
    L2Ink := L2Bright[Color];
    DrawPipe(Board[I, J], LensX + 8 * (J - LensJ), LensY + 8 * (I - LensI));
  end;
end;

{ Paints a frame around the lens and around its section in the big picture. }
procedure DrawLens;
begin
  L2Ink := 0;
  Rect(LensX - 1, LensY - 1, LensX + 96, LensY + 96, False);
  Rect(MapX + LensJ - 1, MapY + LensI - 1, MapX + LensJ + 12, MapY + LensI + 12, False);
end;

{ Paints the whole board, all pipes in the color Color, and counts the cells. }
procedure DrawMap(Color: Byte);
var
  I, J: Byte;
begin
  Open := 0;
  Total := 0;
  for I := 0 to Size - 1 do
    for J := 0 to Size - 1 do
      if Board[I, J] = '#' then
        DrawCell(I, J, WallColor)
      else
      begin
        Inc(Total);
        if Board[I, J] <= #3 then
          Inc(Open)
        else
          DrawCell(I, J, Color);
      end;
end;

{ One pass over the whole board: completes each open cell for which only one
  piece of pipe is possible. False if there was none left. }
function Fix: Boolean;
var
  I, J, K: Byte;
  C, D: Char;
  N, W, S, E: Boolean;
begin
  Fix := False;

  for I := 1 to Size - 2 do
  begin
    for J := 1 to Size - 2 do
    begin
      C := Board[I, J];
      if C <= #3 then
      begin
        K := 0;

        N := Board[I - 1, J] in ['|', '7', 'F'];
        W := Board[I, J - 1] in ['-', 'L', 'F'];
        S := Board[I + 1, J] in ['|', 'J', 'L'];
        E := Board[I, J + 1] in ['-', 'J', '7'];

        if W and E then
        begin
          D := '-';
          Inc(K);
        end;

        if N and S then
        begin
          D := '|';
          Inc(K);
        end;

        if S and E then
        begin
          D := 'F';
          Inc(K);
        end;

        if S and W then
        begin
          D := '7';
          Inc(K);
        end;

        if N and E then
        begin
          D := 'L';
          Inc(K);
        end;

        if N and W then
        begin
          D := 'J';
          Inc(K);
        end;

        if K = 0 then
        begin
          N := Board[I - 1, J] in ['#', '-', 'J', 'L', #2, #3];
          W := Board[I, J - 1] in ['#', '|', 'J', '7', #1, #3];
          S := (Board[I + 1, J] in ['#', '-', '7', 'F']) or (C in [#2, #3]);
          E := (Board[I, J + 1] in ['#', '|', 'F', 'L']) or (C in [#1, #3]);

          if not W and not E then
          begin
            D := '-';
            Inc(K);
          end;

          if not N and not S then
          begin
            D := '|';
            Inc(K);
          end;

          if not S and not E then
          begin
            D := 'F';
            Inc(K);
          end;

          if not S and not W then
          begin
            D := '7';
            Inc(K);
          end;

          if not N and not E then
          begin
            D := 'L';
            Inc(K);
          end;

          if not N and not W then
          begin
            D := 'J';
            Inc(K);
          end;
        end;

        if K = 1 then
        begin
          Board[I, J] := D;
          if Rounds = 0 then
            DrawCell(I, J, PassColors[Passes mod 5])
          else
            DrawCell(I, J, ForbidColor);
          Dec(Open);
          Fix := True;
        end;
      end;
    end;

    if CounterDue then ShowCounter(1, 9, 5, Open);
  end;
end;

{ Takes one step in direction D (0 = N, 1 = E, 2 = S, 3 = W) and turns D
  the way the pipe on the new cell continues. }
procedure Step(var I, J, D: Byte);
begin
  case D of
    0: Dec(I);
    1: Inc(J);
    2: Inc(I);
    3: Dec(J);
  end;

  case Board[I, J] of
    'F', 'J': D := D xor 1;       { N <-> O, S <-> W }
    '7', 'L': D := 3 - D;         { N <-> W, O <-> S }
  end;
end;

{ Direction from which a pipe leads into the open cell (I, J), 4 = none.  }
function PipeInto(I, J: Byte): Byte;
begin
  PipeInto := 4;
  if Board[I - 1, J] in ['|', '7', 'F'] then PipeInto := 0;
  if Board[I, J + 1] in ['-', 'J', '7'] then PipeInto := 1;
  if Board[I + 1, J] in ['|', 'J', 'L'] then PipeInto := 2;
  if Board[I, J - 1] in ['-', 'L', 'F'] then PipeInto := 3;
end;

{ Follows the path from each open cell. If the other end is directly to the
  right or below, that connection gets forbidden (the cases left and above
  are found by the other end). Exception: the path already contains all
  cells. Returns the number of newly forbidden connections. }
function Forbid: Integer;
var
  I, J, X, Y, D: Byte;
  Len, N: Integer;
  Right, Down: Boolean;
begin
  N := 0;

  for I := 1 to Size - 2 do
  begin
    for J := 1 to Size - 2 do
      if Board[I, J] <= #3 then
      begin
        Right := (Board[I, J + 1] <= #3) and not (Board[I, J] in [#1, #3]);
        Down := (Board[I + 1, J] <= #3) and not (Board[I, J] in [#2, #3]);
        D := 4;
        if Right or Down then D := PipeInto(I, J);

        if D < 4 then
        begin
          X := I;
          Y := J;
          Len := 1;
          repeat
            Step(X, Y, D);
            Inc(Len);
          until Board[X, Y] <= #3;

          if Len < Total then
          begin
            if Right and (X = I) and (Y = J + 1) then
            begin
              Board[I, J] := Chr(Ord(Board[I, J]) or 1);
              Inc(N);
            end;
            if Down and (X = I + 1) and (Y = J) then
            begin
              Board[I, J] := Chr(Ord(Board[I, J]) or 2);
              Inc(N);
            end;
          end;
        end;
      end;
  end;

  Forbid := N;
end;

{ Fix until nothing works any more. }
procedure FixAll;
begin
  repeat
    Inc(Passes);
    ShowCounter(1, 7, 5, Passes);
    DrawLens;                        { Fix paints over the frame in the big picture }
  until not Fix;
  ShowCounter(1, 9, 5, Open);
  DrawLens;
end;

{ Travels the ring once, starting at the top left cell (always 'F'), and
  paints it in the colors of the rainbow. Returns its length. }
function DrawRing: Integer;
var
  I, J, D: Byte;
  Len: Integer;
begin
  I := 1;
  J := 1;
  D := 1;
  Len := 0;

  repeat
    DrawCell(I, J, RingColors[Len div (Total div 6 + 1)]);
    Step(I, J, D);
    Inc(Len);
  until (I = 1) and (J = 1);

  DrawRing := Len;
end;

function BaseCost(C: Char): Integer;
begin
  case C of
    '|': Exit(2);
    '-': Exit(3);
    'F': Exit(5);
    '7': Exit(7);
    'L': Exit(11);
    'J': Exit(13);
  else
    Exit(0);
  end;
end;

function Cost: Real;
var
  I, J: Integer;
  R: Real;
begin
  R := 0;
  for I := 1 to Size - 2 do
    for J := 1 to Size - 2 do
      R := R + BaseCost(Board[I, J]) * (1.0 + I - 1 + 1000.0 * (J - 1));

  Cost := R;
end;

var
  Time: Real;
  S: String[12];

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.09');

  Time := Frames;

  GotoXY(1, 3); Write('Part 1: n/a');
  GotoXY(1, 4); Write('Part 2: n/a');

  Load('../day09.txt');
  DrawMap(GivenColor);

  GotoXY(1, 6); Write(Size - 2:5, ' size');
  GotoXY(1, 7); Write('      passes');
  GotoXY(1, 8); Write('    0 rounds');
  GotoXY(1, 9); Write(Open:5, ' open');

  Passes := 0;
  Rounds := 0;
  FixAll;
  GotoXY(9, 3); Write(Cost:0:0);

  while (Open > 0) and (Forbid > 0) do
  begin
    Inc(Rounds);
    ShowCounter(1, 8, 5, Rounds);
    FixAll;
  end;

  if Open = 0 then
  begin
    GotoXY(9, 4); Write(Cost:0:0);
  end;

  Str((Frames - Time) / 50:0:1, S);
  Title('AoC 2026.09 [' + S + 's]');

  { Encore, does not count towards the time }
  if Open = 0 then
  begin
    DrawMap(ForbidColor);
    DrawLens;
    GotoXY(1, 9); Write(DrawRing:5, ' in ring');
    DrawLens;
  end;

  ReadKey;
end.
