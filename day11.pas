program Day11;

{$m 2028}

{$i bigint.pas}

{$ifdef SYS_ZXNEXT}
{$i layer2.pas}
{$i advent.pas}
{$endif}

type
  ShortStr = String[15];
  StrArray = array[1..15] of ShortStr;

  (* Numeric interval, upper end is exclusive. Count = how many start
     values end up on each value in [Lower, Upper). *)
  Interval = record
    Lower, Upper: BigInt;
    Count: BigInt;
  end;

  (* Sweep event for Normalize: Delta is added to the running count at Pos. *)
  Event = record
    Pos, Delta: BigInt;
  end;

const
  { Start: 2 endpoints. A rule maps each endpoint to one endpoint, a
    condition adds at most 2 (the cut point and its image), merging only
    removes. day11.txt has 85 conditions: <= 172 endpoints, so <= 171
    pieces after Normalize; Process2 at most doubles that to 342.
    Observed on the Next: at most about 115 after Normalize, so about 230
    during Process2. 300 leaves a margin and fits into memory. }
  MaxIntervals = 300;
  MaxEvents = 600;   { 2 * MaxIntervals }

var
  T: Text;
  S: String;
  Acc: BigInt;

  { Used: 0..MaxIntervals - 1; pasta80 allows no expressions in bounds }
  Intervals: array[0..MaxIntervals] of Interval;
  NumIntervals: Integer;
  Events: array[0..MaxEvents] of Event;
  I: Integer;
  Hits: BigInt;

(*
acc = acc + 48 if acc < 460
acc = 1538 - acc
acc = 2109 - acc if acc > 1055
acc = acc + 513
acc = acc + -8 if acc > 1554
acc = 3937 - acc
acc = 4773 - acc if acc > 2385
acc = acc + 1 if acc > 2380
acc = 4765 - acc if acc < 2382
acc = acc + -1 if acc < 2384
acc = 4769 - acc if acc < 2385
acc = acc + -359
*)

(* C := intersection of A and B. Returns False if the intersection is empty
   (C.Lower >= C.Upper then). C may be the same variable as A or B. *)
function Intersect(var A, B, C: Interval): Boolean;
begin
  if BigCmp(A.Lower, B.Lower) > 0 then C.Lower := A.Lower else C.Lower := B.Lower;
  if BigCmp(A.Upper, B.Upper) < 0 then C.Upper := A.Upper else C.Upper := B.Upper;
  Intersect := BigCmp(C.Lower, C.Upper) < 0;
end;

(* Splits S at (multiple) spaces into Parts[1..Count]. At most 15 parts
   of up to 15 chars each; extra parts are ignored, longer ones truncated. *)
procedure SplitStr(S: String; var Parts: StrArray; var Count: Integer);
var
  I, Start: Integer;
begin
  Count := 0;
  I := 1;
  while (I <= Length(S)) and (Count < 15) do
  begin
    while (I <= Length(S)) and (S[I] = ' ') do I := I + 1;
    if I <= Length(S) then
    begin
      Start := I;
      while (I <= Length(S)) and (S[I] <> ' ') do I := I + 1;
      Count := Count + 1;
      Parts[Count] := Copy(S, Start, I - Start);
    end;
  end;
end;

procedure Process(S: String);
var
  A: StrArray;
  N, I, J: Integer;
  B: Boolean;
  C: Char;
  T: ShortStr;
  Temp, Temp2, Cond: BigInt;

  function Next: ShortStr;
  begin
    if I > N then Exit('');

    Next := A[I];
    Inc(I);
  end;

  procedure Error(S: String);
  begin
    WriteLn(S);
    Halt;
  end;

begin
  SplitStr(S, A, N);

  I := 1;

  if Next <> 'acc' then Error('acc expected');
  if Next <> '=' then Error('= expected');

  T := Next;
  if T = 'acc' then
  begin
    Temp := Acc;

    T := Next;
    C := T[1];
    BigVal(Next, Temp2);

    case C of
      '+': BigAdd(Temp, Temp2);
      '-': BigSub(Temp, Temp2);
    else
      Error('operator expected');
    end;
  end
  else
  begin
    BigVal(T, Temp);
    T := Next;
    C := T[1];
    if Next <> 'acc' then Error('acc expected');

    case C of
      '+': BigAdd(Temp, Acc);
      '-': BigSub(Temp, Acc);
    else
      Error('operator expected');
    end;
  end;

  if Next = 'if' then
  begin
    if Next <> 'acc' then Error('acc expected');

    T := Next;
    C := T[1];
    BigVal(Next, Cond);
    J := BigCmp(Acc, Cond);

    case C of
      '<': if J < 0 then Acc := Temp;
      '>': if J > 0 then Acc := Temp;
    else
      Error('operator expected');
    end;
  end
  else Acc := Temp;
end;

(* Applies one rule to all intervals. "acc = acc + X" shifts, "acc = X - acc"
   mirrors. With a condition, each interval is split into the part that
   satisfies it (transformed) and the rest (unchanged). If both parts are
   non-empty, the rest stays in place and the transformed part is appended
   at the end; otherwise the one non-empty part stays in place. *)
procedure Process2(S: String);
var
  A: StrArray;
  N, I, Count: Integer;
  Temp, Cond: BigInt;
  Negate: Boolean;
  Match, Rest, M, R: Interval;

  (* Applies the rule's arithmetic to X. *)
  procedure Apply(var X: Interval);
  var
    Old: BigInt;
  begin
    if Negate then
    begin
      (* Temp - [L, U) = (Temp - U, Temp - L] = [Temp - U + 1, Temp - L + 1) *)
      Old := X.Upper;
      X.Upper := Temp;
      BigSub(X.Upper, X.Lower);
      BigAdd(X.Upper, BigOne);
      X.Lower := Temp;
      BigSub(X.Lower, Old);
      BigAdd(X.Lower, BigOne);
    end
    else
    begin
      BigAdd(X.Lower, Temp);
      BigAdd(X.Upper, Temp);
    end;
  end;

begin
  SplitStr(S, A, N);

  // Arithmetic: acc = acc + Temp, acc = Temp + acc or acc = Temp - acc -----
  if A[3] = 'acc' then
  begin
    BigVal(A[5], Temp);
    if A[4] = '-' then BigNeg(Temp);
    Negate := False;
  end
  else
  begin
    BigVal(A[3], Temp);
    Negate := A[4] = '-';
  end;

  { Check N: A[6..] may still hold parts of the previous line }
  if (N >= 9) and (A[6] = 'if') then
  begin
    // Condition, intervals may be split --------------------------------------
    BigVal(A[9], Cond);
    if A[8] = '<' then
    begin
      Match.Lower := BigMin; Match.Upper := Cond;
      Rest.Lower := Cond;    Rest.Upper := BigMax;
    end
    else
    begin
      BigAdd(Cond, BigOne);
      Match.Lower := Cond;   Match.Upper := BigMax;
      Rest.Lower := BigMin;  Rest.Upper := Cond;
    end;

    { Only the intervals that existed before this rule }
    Count := NumIntervals;
    for I := 0 to Count - 1 do
      if Intersect(Intervals[I], Match, M) then
      begin
        M.Count := Intervals[I].Count;
        Apply(M);
        if Intersect(Intervals[I], Rest, R) then
        begin
          if NumIntervals >= MaxIntervals then
          begin
            WriteLn('Too many intervals');
            Halt;
          end;
          R.Count := Intervals[I].Count;
          Intervals[I] := R;
          Intervals[NumIntervals] := M;
          Inc(NumIntervals);
        end
        else
          Intervals[I] := M;
      end;
  end
  else
  begin
    // No condition, just adjust existing intervals ---------------------------
    for I := 0 to NumIntervals - 1 do
      Apply(Intervals[I]);
  end;
end;

(* Makes the intervals disjoint by a sweep over all endpoints: each interval
   adds its Count at Lower and removes it at Upper. Between two consecutive
   endpoints the running sum is the count of that piece. Pieces with count 0
   are dropped, adjacent pieces with the same count are merged. The result is
   sorted by Lower. *)
procedure Normalize;
var
  N, I, J, K: Integer;
  X: Event;
  Sum: BigInt;
  Done, Merged: Boolean;
begin
  N := 2 * NumIntervals;
  for I := 0 to NumIntervals - 1 do
  begin
    Events[2 * I].Pos := Intervals[I].Lower;
    Events[2 * I].Delta := Intervals[I].Count;
    Events[2 * I + 1].Pos := Intervals[I].Upper;
    Events[2 * I + 1].Delta := Intervals[I].Count;
    BigNeg(Events[2 * I + 1].Delta);
  end;

  { Insertion sort by Pos; there are only a few hundred events }
  for I := 1 to N - 1 do
  begin
    X := Events[I];
    J := I;
    Done := False;
    while (J > 0) and not Done do
      if BigCmp(Events[J - 1].Pos, X.Pos) > 0 then
      begin
        Events[J] := Events[J - 1];
        Dec(J);
      end
      else
        Done := True;
    Events[J] := X;
  end;

  { Sweep; the pieces are written back into Intervals[0..K - 1] }
  K := 0;
  Sum := BigZero;
  for I := 0 to N - 2 do
  begin
    BigAdd(Sum, Events[I].Delta);
    if (BigCmp(Events[I + 1].Pos, Events[I].Pos) > 0) and
       (BigCmp(Sum, BigZero) > 0) then
    begin
      Merged := False;
      if K > 0 then
        if (BigCmp(Intervals[K - 1].Upper, Events[I].Pos) = 0) and
           (BigCmp(Intervals[K - 1].Count, Sum) = 0) then
        begin
          Intervals[K - 1].Upper := Events[I + 1].Pos;
          Merged := True;
        end;

      if not Merged then
      begin
        if K >= MaxIntervals then
        begin
          WriteLn('Too many intervals');
          Halt;
        end;
        Intervals[K].Lower := Events[I].Pos;
        Intervals[K].Upper := Events[I + 1].Pos;
        Intervals[K].Count := Sum;
        Inc(K);
      end;
    end;
  end;

  NumIntervals := K;
end;

{$ifdef SYS_ZXNEXT}
const
  TreeCenter = 128;  { x around which each row of the tree is centered }
  TreeTop = 37;      { y of the row for rule 1; 155 rules end at y 191 }
  MaxRules = 160;    { day11.txt has 155 }

var
  StartTime: Real;   { Frames at program start, 50 per second }
  Widths: array[1..MaxRules] of Byte;   { tree width per rule, for candles }

(* Switches the character width. Code 30 also moves the cursor to the next
   line, which would scroll in row 24, so go to the top first. *)
procedure CharWidth(W: Integer);
begin
  GotoXY(1, 1);
  Write(#30, Chr(W));
end;

(* Pads S with spaces to Len characters, or truncates it. *)
function Pad(S: String; Len: Integer): String;
begin
  if Length(S) > Len then S := Copy(S, 1, Len);
  while Length(S) < Len do S := S + ' ';
  Pad := S;
end;

(* Elapsed time since StartTime in seconds, one decimal. *)
function Elapsed: String;
var
  S: String;
begin
  Str((Frames - StartTime) / 50 :0:1, S);
  Elapsed := S;
end;

(* Title bar, then 5 pixel characters (51 per row) for the status row. *)
procedure ShowFrame;
begin
  L2Init;
  Title('AoC 2026.11');
  CharWidth(5);
end;

(* Status after rule number Rule (text S): rule number and text in row 3,
   and one row of the tree: NumIntervals pixels wide, centered on
   TreeCenter, at y = TreeTop + Rule - 1. *)
procedure ShowStatus(Rule: Integer; S: String);
var
  X, Y: Integer;
  R: String;
begin
  Str(Rule, R);
  GotoXY(1, 3); Write(Pad('Rule ' + R + ': ' + S, 50));

  if Rule <= MaxRules then
    if NumIntervals > 255 then Widths[Rule] := 255
    else Widths[Rule] := NumIntervals;

  if NumIntervals > 0 then
  begin
    X := TreeCenter - NumIntervals div 2;
    Y := TreeTop + Rule - 1;
    TextColor(4);
    Rect(X, Y, X + NumIntervals - 1, Y, True);
    TextColor(0);
  end;
end;

(* Candle standing on tree row Y, body columns X..X+2:

     .#.    yellow flame (bright), 3 pixels high
     ###
     .#.
     .#.    black wick
     ###    red body, 8 pixels
     ...
     ###    bottom row is Y - 1, so the candle sits on row Y *)
procedure Candle(X, Y: Integer);
begin
  TextColor(2);
  Rect(X, Y - 8, X + 2, Y - 1, True);
  TextColor(0);
  Rect(X + 1, Y - 9, X + 1, Y - 9, True);
  BrightOn;
  TextColor(6);
  Rect(X + 1, Y - 12, X + 1, Y - 10, True);
  Rect(X, Y - 11, X + 2, Y - 11, True);
  BrightOff;
  TextColor(0);
end;

(* Three candles on each side of the tree, symmetric, at the given
   percentages of the tree height, centered on the outermost pixel of that
   row. Rules = number of tree rows. *)
procedure Candles(Rules: Integer);
const
  At: array[0..2] of Integer = (30, 55, 80);
var
  I, R, W: Integer;
begin
  if Rules > MaxRules then Rules := MaxRules;

  for I := 0 to 2 do
  begin
    R := Rules * At[I] div 100;
    if R >= 1 then
    begin
      W := Widths[R];
      Candle(TreeCenter - W div 2 - 1, TreeTop + R - 1);
      Candle(TreeCenter - W div 2 + W - 2, TreeTop + R - 1);
    end;
  end;
end;

(* Bright yellow star, 7 x 7 pixels, centered on TreeCenter, sitting on
   top of the tree (bottom row is TreeTop - 1). Bit 6 is the left column. *)
procedure Star;
const
  Rows: array[0..6] of Byte = (
    $08,   { ...#... }
    $08,   { ...#... }
    $7F,   { ####### }
    $3E,   { .#####. }
    $1C,   { ..###.. }
    $36,   { .##.##. }
    $22);  { .#...#. }
var
  X, Y: Integer;
begin
  BrightOn;
  TextColor(6);
  for Y := 0 to 6 do
    for X := 0 to 6 do
      if (Rows[Y] shr (6 - X)) and 1 = 1 then
        Plot(TreeCenter - 3 + X, TreeTop - 7 + Y);
  BrightOff;
  TextColor(0);
end;

const
  ResultW = 7;       { character width for the results: 36 columns }

(* Frame like a group box around a text of Len characters from column Col
   in row Row + 1 (ResultW pixel characters). The top edge runs through row
   Row, where Caption is written. Same as in day08. *)
procedure GroupBox(Col, Row, Len: Integer; Caption: String);
begin
  Rect((Col - 1) * ResultW - 4, (Row - 1) * 8 + 4,
       (Col - 1 + Len) * ResultW + 3, Row * 8 + 10, False);
  GotoXY(Col, Row);
  Write(' ', Caption, ' ');
end;

(* Group box of Len characters from column Col, with Value right-aligned
   inside. *)
procedure ResultBox(Col, Len: Integer; Caption, Value: String);
begin
  GroupBox(Col, 3, Len, Caption);
  GotoXY(Col + Len - Length(Value), 4);
  Write(Value);
end;

(* Final screen: clears the status row, then "Part 1" and "Part 2" with
   their solutions in two group boxes of the same size (rows 3 and 4), the
   left one from column 2 (frame at x = 3), the right one up to column 36
   (frame at x = 255), so both are symmetric around the tree. Total time
   in the title bar. *)
procedure ShowResult(Part1, Part2: String);
var
  Len: Integer;
begin
  GotoXY(1, 3); Write(Pad('', 50));
  CharWidth(ResultW);

  { Both boxes as wide as the longer value, at least ' Part n ' }
  Len := Length(Part1);
  if Length(Part2) > Len then Len := Length(Part2);
  if Len < 8 then Len := 8;

  ResultBox(2, Len, 'Part 1', Part1);
  ResultBox(37 - Len, Len, 'Part 2', Part2);

  CharWidth(8);
  Title('AoC 2026.11 [' + Elapsed + 's]');
end;
{$endif}

var
  Rule: Integer;
  Target: BigInt;    { part 2: count the start values that end up here }
  P2: String;

begin
{$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  ShowFrame;
  StartTime := Frames;

  OpenInput(T, '../day11.txt');
{$else}
  Assign(T, ParamStr(1));
  Reset(T);
{$endif}

  BigVal('2026', Acc);
  BigVal('2026', Target);
  { Far outside all input numbers (< 10^15), but small enough that 155
    shifts/mirrors by at most 10^15 each cannot overflow 2^63 }
  BigVal('-1000000000000000000', Intervals[0].Lower);
  BigVal('1000000000000000000', Intervals[0].Upper);
  Intervals[0].Count := BigOne;
  NumIntervals := 1;
  Rule := 0;

  while not Eof(T) do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      Inc(Rule);
      Process(S);
      Process2(S);
      Normalize;
{$ifdef SYS_ZXNEXT}
      ShowStatus(Rule, S);
{$else}
      WriteLn(NumIntervals:5, '  ', S);
{$endif}
    end;
  end;

  Close(T);

  { Intervals are disjoint now, so at most one contains Target }
  Hits := BigZero;
  for I := 0 to NumIntervals - 1 do
    if (BigCmp(Intervals[I].Lower, Target) <= 0) and
       (BigCmp(Target, Intervals[I].Upper) < 0) then
      BigAdd(Hits, Intervals[I].Count);

  BigStr(Acc, S);
  BigStr(Hits, P2);

{$ifdef SYS_ZXNEXT}
  Candles(Rule);
  Star;
  ShowResult(S, P2);
  ReadKey;
{$else}
  WriteLn(NumIntervals, ' intervals');
  WriteLn('Part 1: ', S);
  WriteLn('Part 2: ', P2);
{$endif}
end.
