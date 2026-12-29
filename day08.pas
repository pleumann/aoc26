program Day08;

{$m 2048}

{$i layer2.pas}
{$i advent.pas}
{$I bigint.pas}

const
  BigEight: BigInt = (8, 0, 0, 0, 0, 0, 0, 0);

var
  Source: array[0..2047] of Integer;
  Buffer: array[0..2047] of Char;
  Position, Start, Count, I, N, Q, C: Integer;
  S: String[31];
  TT: Text;

  P, PI, BigC: BigInt;

procedure AddChar(C: Char; I: Integer);
begin
  //Write(C);
  Buffer[Position] := C;
  Source[Position] := I;
  Inc(Position);
end;

procedure IntToBig(I: Integer; var X: BigInt);
begin
  X := BigZero;
  X[0] := Lo(I);
  X[1] := Hi(I);
end;

function BigToInt(var X: BigInt): Integer;
begin
  BigToInt := X[0] + 256 * X[1];
end;

{ Like _Backwards, but exact with BigInt:
    J := (ISqrt(8 * (P - C) + 1) - 1) div 2
    S := C + J * (J + 1) div 2
    P := 2 * J - (P - S) }
procedure Backwards(var P: BigInt);
var
  X, J, S, R: BigInt;
  Y: String;
begin
  { #9 = cursor right: leaves the cell untouched, so the number line stays
    visible between the numbers }
  BigStr(P, Y);
  Write(Y, #9);

  while BigCmp(P, BigC) >= 0 do
  begin
    X := P;
    BigSub(X, BigC);
    BigMul(X, BigEight);
    BigAdd(X, BigOne);
    BigSqrt(X);
    BigSub(X, BigOne);
    BigDiv(X, BigTwo, R);
    J := X;

    S := J;
    BigAdd(S, BigOne);
    BigMul(S, J);
    BigDiv(S, BigTwo, R);
    BigAdd(S, BigC);

    { 2 * J + S - P, in this order, so that nothing becomes negative }
    X := J;
    BigAdd(X, J);
    BigAdd(X, S);
    BigSub(X, P);
    P := X;

    BigStr(P, Y);
    if Length(Y) < 2 then Write(#9);   { instead of Y:2, which pads with spaces }
    Write(Y, #9);
  end;
end;

{ Number line for text row Row, to be drawn before the text: a horizontal
  line in pixel row Mid of the character cell. The digits paint over their
  cells with the paper color, the gaps (cursor right) leave the line alone.
  So it seems to run behind the numbers. Arrow head at x = Tip, just before
  the inverse column (column 51, x = 250..254). }
const
  Trunk = 4;     { x of the vertical trunk on the left, lines begin at x = 10 }

procedure NumberLine(Row: Integer);
const
  Mid = 4;
  Tip = 245;
var
  K, Top: Integer;
begin
  Top := (Row - 1) * 8;

  Plot(Trunk, Top + Mid);   { branches off the trunk }
  Draw(Tip - Trunk, 0);

  for K := 0 to 3 do
    Rect(Tip - K, Top + Mid - K, Tip - K, Top + Mid + K, True);
end;

{ Time in frames (50 per second), gross, including all pauses }
var
  StartTime: Real;

{ Part 1 as a pyramid: step R (from 1) becomes row R with Len dots of
  2 x 2 pixels, 3 pixels apart, centered horizontally around x = TriCenter,
  starting at y = TriTop.
  Rows that do not fit on the screen are left out; only visible rows slow
  things down, so that one can watch it grow. }
const
  TriTop = 32;   { row 5; 'Part 1:' and 'Part 2:' come only after that }

var
  TriCenter: Integer;   { x center of the pyramid, see main program }

procedure TriangleRow(R, Len: Integer);
var
  K, X, X0, Y: Integer;
begin
  Y := TriTop + 3 * (R - 1);
  if Y + 1 <= 191 then
  begin
    X0 := TriCenter - (3 * Len - 1) div 2;
    for K := 0 to Len - 1 do
    begin
      X := X0 + 3 * K;
      Rect(X, Y, X + 1, Y + 1, True);
    end;
    Delay(20);
  end;
end;

{ Highlights the dot for buffer position Pos in the current color.
  Step R covers the positions C + R(R-1)/2 .. C + R(R+1)/2 - 1, as dots
  from left to right. Seed positions (< C) have no dot. }
procedure HighlightDot(Pos: Integer);
var
  R, K, X, Y: Integer;
begin
  if Pos >= C then
  begin
    R := 1;
    while C + R * (R + 1) div 2 <= Pos do Inc(R);
    K := Pos - (C + R * (R - 1) div 2);

    Y := TriTop + 3 * (R - 1);
    if Y + 1 <= 191 then
    begin
      X := TriCenter - (3 * R - 1) div 2 + 3 * K;
      Rect(X, Y, X + 1, Y + 1, True);
    end;
  end;
end;

{ Frame like a GroupBox around a line of text with Len characters, starting
  at column Col in row Row + 1 (characters TopW pixels wide). The upper edge
  runs through the middle of row Row; the label is then written over it with
  a space on either side and thus interrupts the line. }
const
  TopW = 7;      { Character width at the top (header, frames): 256 div 7 = 36 columns }
  TopCols = 36;

procedure GroupBox(Col, Row, Len: Integer; Caption: String);
begin
  Rect((Col - 1) * TopW - 4, (Row - 1) * 8 + 4,
       (Col - 1 + Len) * TopW + 3, Row * 8 + 10, False);
  GotoXY(Col, Row);
  Write(' ', Caption, ' ');
end;

{ Switches the character width. Code 30 also moves the cursor to the next
  line, which would scroll in line 24. So go to the top first. }
procedure CharWidth(W: Integer);
begin
  GotoXY(1, 1);
  Write(#30, Chr(W));
end;

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.08');
  StartTime := Frames;
  CharWidth(TopW);   { from here on characters 7 pixels wide: 36 per line }
  OpenInput(TT, '../day08.txt');

  ReadLn(TT, S);
  Q := Pos(':', S);
  S := Copy(S, Q + 2, 255);

  GotoXY(1, 3); Write('Seed: ', S);
  C := Length(S);
  IntToBig(C, BigC);

  //WriteLn('C=', C);

  for I := 1 to Length(S) do
    AddChar(S[I], 0);

  ReadLn(TT, S);
  Q := Pos(':', S);
  S := Copy(S, Q + 2, 255);
  GotoXY(20, 3); Write('Password: ', S, ',');
  Val(S, Start);

  ReadLn(TT, S);
  Q := Pos(':', S);
  S := Copy(S, Q + 2, 255);
  Write(S);
  Val(S, Count);

  Close(TT);

  { Pyramid at the right edge: determine the number of steps in advance (step
    N ends at position C + N(N+1)/2) and place the center so that the lowest
    visible row ends at x = 255. 53 rows fit below TriTop. }
  N := 1;
  while C + N * (N + 1) div 2 < Start + Count do Inc(N);
  if N > 53 then N := 53;
  TriCenter := 255 - (3 * N - 2) + (3 * N - 1) div 2;

  N := 1;
  while Position < Start + Count do
  begin
    //WriteLn('Step ', N);
    for I := N - 1 downto 0 do
      AddChar(Buffer[N + I - 1], N + I - 1);

    TriangleRow(N, N);

    Inc(N);
//    WriteLn;
  end;

//  WriteLn('Done.');

  { Highlight the password dots in red and at the same time print the letters
    on the left in line 6, below 'Part 1:' in line 5. The pyramid is on the
    right (top at x = TriCenter), the left is free up to x = 127. }
  GroupBox(2, 5, Count, 'Part 1');
  GotoXY(2, 6);
  for I := 0 to Count - 1 do
  begin
    TextColor(Red);
    HighlightDot(Start + I - 1);
    TextColor(Black);
    Write(Buffer[Start + I - 1]);
    Delay(150);
  end;
  TextColor(Black);

  { Leave the pyramid for a while, then clear the whole area from line 4
    (ink = paper color), otherwise dots would remain in the gaps }
  Delay(3000);

  { Clear the pyramid (ink = paper color), the part 1 frame on the left (up
    to x = 121, lines 5..7) stays }
  TextColor(White);
  Rect((1 + Count) * TopW + 5, 24, 255, 55, True);
  Rect(0, 56, 255, 191, True);
  TextColor(Black);

  { Part 2 right-aligned next to it (x = 136..255), letters from column 21 }
  GroupBox(TopCols + 1 - Count, 5, Count, 'Part 2');

  CharWidth(5);   { Table in characters 5 pixels wide: 51 per line }

  //for I := 0 to Position - 1 do
  //begin
  //  Write(I:2, '[', Source[I]:3, '] ');
  //end;

  for I := 0 to Count - 1 do
  begin
    { Extend the trunk on the left line by line, from the previous line to
      this one (the line of row 9 + I is at y = 68 + 8 * I); the number line
      branches off it }
    if I > 0 then
    begin
      Plot(Trunk, 60 + 8 * I);
      Draw(0, 8);
    end;
    NumberLine(9 + I);         { first, the text goes on top }

    GotoXY(3, 9 + I);          { 2 characters (10 pixels) of space for the trunk }
    { P := 100000000000000 + Start + I - 1 }
    BigVal('100000000000000', P);
    IntToBig(Start + I - 1, PI);
    BigAdd(P, PI);
    Backwards(P);

    GotoXY(51, 9 + I);
    TextColor(Red);
    Write(Buffer[BigToInt(P)]);  { no WriteLn: it would scroll in line 24 }
    TextColor(Black);

    { Letter also goes into the part 2 frame at the top, TopW pixels wide }
    CharWidth(TopW);
    GotoXY(TopCols + 1 - Count + I, 6);
    Write(Buffer[BigToInt(P)]);
    CharWidth(5);
  end;

  { Time into the title, which needs characters 8 pixels wide }
  Str((Frames - StartTime) / 50 :0:1, S);
  CharWidth(8);
  Title('AoC 2026.08 [' + S + 's]');

  ReadKey;
end.
