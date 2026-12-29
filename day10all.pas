program Day10All;

{ Day 10, both parts, for Free Pascal.

  Part 1 (as in day10p1.pas): Bellman-Ford over the whole grid, sum of the
  distances of all 'S' to the nearest '@', product over all grids.

  Part 2: A grid consists of n mazes
  of the same size next to each other, one per robot, separated by a column
  of '#'. The start ('@') is always top left, the target ('S') bottom right.
  All robots get the same commands, one that faces a wall stays where it is.
  We want the smallest number of steps until all are at the target.

  A state is the tuple of the positions of all robots. The free cells of each
  maze are numbered (CellNo/CellPos), so each position needs CellBits bits
  and a state KeyBits = n * CellBits bits.

  For each grid the method is chosen by the space needed:
  - Breadth-first search with a bit field, if 2^KeyBits bits fit into
    MaxKeyBits: each state has one bit, the states of a round are in a list.
  - Otherwise depth-first search with iterative deepening and a table of
    fixed size as memory (a collision overwrites the old entry).

  Usage: day10all [file], without a file day10.txt. }

const
  MaxRows = 50;         { day10.txt: at most 49 rows }
  MaxCols = 100;        { day10.txt: at most 97 columns }

  MaxRobot = 14;        { at most 15 robots }
  MaxPos = 2499;        { Positions per maze: Stride * Stride }
  MaxKeyBits = 26;      { Bit field of at most 2^26 bits = 8 MB }
  TableSize = 1000003;  { Depth-first search: entries in the memory }
  MaxLimit = 1000;      { Depth-first search: at most this many steps }

  StartChar = '@';
  TargetChar = 'S';

type
  Cells = array[0..MaxRobot] of Integer;  { Cell number of each robot }

var
  T: Text;
  GridNum: Integer;

  { Part 1 }
  Board: array[1..MaxRows, 1..MaxCols] of Char;
  Round: array[1..MaxRows, 1..MaxCols] of Integer;   { Distance to the
                                               nearest '@', 9999 = none yet }
  Rows, Cols: Integer;

  { Part 2 }
  NumRobots, Size, Stride, PosCount: Integer;
  CellNo: array[0..MaxRobot, 0..MaxPos] of Integer;   { -1 = wall }
  CellPos: array[0..MaxRobot, 0..MaxPos] of Integer;
  NumCells, CellBits, KeyBits: Integer;
  Delta: array[0..3] of Integer;              { left, right, up, down }

  Product1, Product2: Real;

procedure Fail(S: String);
begin
  WriteLn('Grid ', GridNum, ': ', S);
  Halt;
end;

{ Reads the next board from T into Board[1..Rows, 1..Cols]. Empty lines
  before it are skipped, the board ends at an empty line or at the end of
  the file. False if there are no more boards. }
function ReadGrid: Boolean;
var
  S: String;
begin
  Rows := 0;
  Cols := 0;

  S := '';
  while (S = '') and not Eof(T) do
    ReadLn(T, S);

  while S <> '' do
  begin
    if Rows = MaxRows then Fail('too many rows');
    if Length(S) > MaxCols then Fail('too many columns');
    if Cols = 0 then
      Cols := Length(S)
    else if Length(S) <> Cols then
      Fail('width differs');

    Inc(Rows);
    Move(S[1], Board[Rows, 1], Cols);

    if Eof(T) then
      S := ''
    else
      ReadLn(T, S);
  end;

  ReadGrid := Rows > 0;
end;

{ ---------------------------------------------------------------------- }
{ Part 1: Bellman-Ford (from day10p1.pas).                                  }
{ ---------------------------------------------------------------------- }

{ Sets Round to 0 for each start position ('@') and to 9999 ("infinite")
  for all other cells. }
procedure FindStarts;
var
  I, J: Integer;
begin
  for I := 1 to Rows do
    for J := 1 to Cols do
      if Board[I, J] = StartChar then
        Round[I, J] := 0
      else
        Round[I, J] := 9999;
end;

{ Sum of the distances of all targets ('S') to the nearest '@'. }
function Sum: Integer;
var
  I, J, N: Integer;
begin
  N := 0;
  for I := 1 to Rows do
    for J := 1 to Cols do
      if Board[I, J] = TargetChar then N := N + Round[I, J];
  Sum := N;
end;

{ One pass over the whole board (Bellman-Ford, Gauss-Seidel variant):
  Each free cell takes the distance of a neighbor (left, right, up, down)
  plus 1, if that is shorter than its value so far. Values that were already
  improved in this pass take effect immediately.
  Returns True if something has changed; repeated until False, Round holds
  the shortest distance of each cell to the nearest '@'.
  The outer border is left out: it consists only of '#', so all inner cells
  have four neighbors on the board, and no range checks are needed. Walls
  keep 9999 and thus contribute nothing. }
function DoRound: Boolean;
var
  I, J: Integer;

  procedure Update(Src: Integer; var Dst: Integer);
  begin
    if Src + 1 < Dst then
    begin
      Dst := Src + 1;
      DoRound := True;
    end;
  end;

begin
  DoRound := False;

  for I := 2 to Rows - 1 do
    for J := 2 to Cols - 1 do
      if Board[I, J] <> '#' then
      begin
        Update(Round[I - 1, J], Round[I, J]);
        Update(Round[I, J - 1], Round[I, J]);
        Update(Round[I + 1, J], Round[I, J]);
        Update(Round[I, J + 1], Round[I, J]);
      end;
end;

function Part1: Integer;
begin
  FindStarts;
  repeat
  until not DoRound;
  Part1 := Sum;
end;

{ ---------------------------------------------------------------------- }
{ Part 2: Extract the mazes from Board and number their cells.            }
{ ---------------------------------------------------------------------- }

{ Determines n and Size, checks the format and fills CellNo/CellPos. }
procedure SplitMazes;
var
  I, X, Y, P, N: Integer;
  C: Char;
begin
  NumRobots := 0;
  for X := 1 to Cols do
    if Board[2, X] = StartChar then Inc(NumRobots);
  if NumRobots = 0 then Fail('no @');
  if NumRobots > MaxRobot + 1 then Fail('too many mazes');
  if (Cols - 1) mod NumRobots <> 0 then Fail('width does not fit');

  Size := (Cols - 1) div NumRobots - 1;
  Stride := Size + 2;
  PosCount := Stride * Stride;
  if Rows <> Stride then Fail('maze not square');
  if PosCount > MaxPos + 1 then Fail('mazes too large');

  NumCells := 0;
  for I := 0 to NumRobots - 1 do
  begin
    N := 0;
    for Y := 0 to Size + 1 do
      for X := 0 to Size + 1 do
      begin
        P := Y * Stride + X;
        C := Board[Y + 1, 1 + I * (Size + 1) + X];
        if C = '#' then
          CellNo[I, P] := -1
        else
        begin
          if (X = 0) or (Y = 0) or (X = Size + 1) or (Y = Size + 1) then
            Fail('outer wall open');
          if (C = StartChar) <> ((X = 1) and (Y = 1)) then
            Fail('@ not top left');
          if (C = TargetChar) <> ((X = Size) and (Y = Size)) then
            Fail('S not bottom right');
          CellNo[I, P] := N;
          CellPos[I, N] := P;
          Inc(N);
        end;
      end;
    if N > NumCells then NumCells := N;
  end;

  CellBits := 1;
  while (1 shl CellBits) < NumCells do Inc(CellBits);
  KeyBits := NumRobots * CellBits;

  Delta[0] := -1;
  Delta[1] := 1;
  Delta[2] := -Stride;
  Delta[3] := Stride;
end;

{ Cell of robot I after a step from cell C in direction Dir. }
function StepCell(I, C, Dir: Integer): Integer;
var
  D: Integer;
begin
  D := CellNo[I, CellPos[I, C] + Delta[Dir]];
  if D < 0 then
    StepCell := C              { Wall: stays where it is }
  else
    StepCell := D;
end;

{ Number of the start or target cell of robot I. }
function StartCell(I: Integer): Integer;
begin
  StartCell := CellNo[I, Stride + 1];
end;

function GoalCell(I: Integer): Integer;
begin
  GoalCell := CellNo[I, Size * Stride + Size];
end;

{ ---------------------------------------------------------------------- }
{ Breadth-first search with a bit field. The key of a state has KeyBits   }
{ bits, robot I starts at bit I * CellBits. The lists contain the keys    }
{ of the states of a round.                                               }
{ ---------------------------------------------------------------------- }

var
  Seen: array of Byte;
  States: Int64;

function MakeKey(var P: Cells): Int64;
var
  I: Integer;
  K: Int64;
begin
  K := 0;
  for I := NumRobots - 1 downto 0 do
    K := (K shl CellBits) or P[I];
  MakeKey := K;
end;

procedure SplitKey(K: Int64; var P: Cells);
var
  I: Integer;
begin
  for I := 0 to NumRobots - 1 do
  begin
    P[I] := K and ((1 shl CellBits) - 1);
    K := K shr CellBits;
  end;
end;

{ Sets the bit for K. False if it was already set. }
function MarkKey(K: Int64): Boolean;
var
  M: Byte;
begin
  M := 1 shl (K and 7);
  if (Seen[K shr 3] and M) <> 0 then
    MarkKey := False
  else
  begin
    Seen[K shr 3] := Seen[K shr 3] or M;
    MarkKey := True;
  end;
end;

{ Smallest number of steps, -1 if the target cannot be reached. }
function SearchBfs: Integer;
var
  Cur, Nxt: array of Int64;
  CurLen, NxtLen, J: Int64;
  P, Q: Cells;
  Rnd, Dir, I: Integer;
  Goal, K: Int64;
  Moved: Boolean;
begin
  SetLength(Seen, 0);
  SetLength(Seen, (Int64(1) shl KeyBits + 7) div 8);   { with zeros }

  for I := 0 to NumRobots - 1 do
    P[I] := GoalCell(I);
  Goal := MakeKey(P);

  for I := 0 to NumRobots - 1 do
    P[I] := StartCell(I);
  K := MakeKey(P);
  if K = Goal then Exit(0);
  MarkKey(K);
  SetLength(Cur, 1);
  Cur[0] := K;
  CurLen := 1;
  States := 1;

  Rnd := 0;
  while CurLen > 0 do
  begin
    Inc(Rnd);
    SetLength(Nxt, 4 * CurLen);
    NxtLen := 0;

    for J := 0 to CurLen - 1 do
    begin
      SplitKey(Cur[J], P);
      for Dir := 0 to 3 do
      begin
        Moved := False;
        for I := 0 to NumRobots - 1 do
        begin
          Q[I] := StepCell(I, P[I], Dir);
          if Q[I] <> P[I] then Moved := True;
        end;

        if Moved then
        begin
          K := MakeKey(Q);
          if MarkKey(K) then
          begin
            if K = Goal then Exit(Rnd);
            Inc(States);
            Nxt[NxtLen] := K;
            Inc(NxtLen);
          end;
        end;
      end;
    end;

    Cur := Nxt;
    CurLen := NxtLen;
    Nxt := nil;
  end;

  SearchBfs := -1;
end;

{ ---------------------------------------------------------------------- }
{ Depth-first search with iterative deepening and memory.                 }
{                                                                        }
{ Dist[I, C] is the distance from cell C to the target in maze I. A path  }
{ is given up if depth + largest distance > Limit. The directions are     }
{ sorted by the sum of the distances.                                     }
{                                                                        }
{ Memory: TableSize entries with the cell numbers of all robots and       }
{ rest + 1 (Limit - depth + 1, 0 = empty). If a state comes up again      }
{ with at most that much rest, the search can be given up.                }
{ ---------------------------------------------------------------------- }

type
  Entry = record
    P: Cells;
    Rem: Integer;
  end;

var
  Dist: array[0..MaxRobot, 0..MaxPos] of Integer;
  Table: array of Entry;
  Limit: Integer;
  Nodes: Int64;

{ Dist by Bellman-Ford: take neighbor + 1 for all cells as long as that is
  shorter, until nothing changes any more. }
procedure FillDist;
var
  I, C, D, Dir: Integer;
  Changed: Boolean;
begin
  for I := 0 to NumRobots - 1 do
  begin
    for C := 0 to NumCells - 1 do
      Dist[I, C] := 9999;
    Dist[I, GoalCell(I)] := 0;
    repeat
      Changed := False;
      for C := 0 to NumCells - 1 do
        for Dir := 0 to 3 do
        begin
          D := StepCell(I, C, Dir);
          if (D <> C) and (Dist[I, D] + 1 < Dist[I, C]) then
          begin
            Dist[I, C] := Dist[I, D] + 1;
            Changed := True;
          end;
        end;
    until not Changed;
  end;
end;

{ True if P has already been searched with a rest of at least Rem;
  otherwise P is entered with Rem. }
function Known(var P: Cells; Rem: Integer): Boolean;
var
  H: LongWord;
  I: Integer;
  Same: Boolean;
begin
  H := 0;
  for I := 0 to NumRobots - 1 do
    H := (H * 31 + LongWord(P[I])) and $FFFFFF;
  H := H mod TableSize;

  Same := Rem + 1 <= Table[H].Rem;
  I := 0;
  while Same and (I < NumRobots) do
  begin
    Same := Table[H].P[I] = P[I];
    Inc(I);
  end;
  if Same then Exit(True);

  Table[H].P := P;
  Table[H].Rem := Rem + 1;
  Known := False;
end;

function Dfs(var P, Prev: Cells; Depth: Integer): Boolean;
var
  Next: array[0..3] of Cells;
  Total, Order: array[0..3] of Integer;
  I, J, K, Dir, H, Count, S: Integer;
  Moved, Back: Boolean;
begin
  Inc(Nodes);

  H := 0;
  for I := 0 to NumRobots - 1 do
    if Dist[I, P[I]] > H then H := Dist[I, P[I]];
  if H = 0 then Exit(True);
  if Depth + H > Limit then Exit(False);
  if Known(P, Limit - Depth) then Exit(False);

  { Generate the next states, leave out useless ones (nobody moves, or
    straight back), sort them by the sum of the distances }
  Count := 0;
  for Dir := 0 to 3 do
  begin
    S := 0;
    Moved := False;
    Back := Depth > 0;
    for I := 0 to NumRobots - 1 do
    begin
      Next[Dir][I] := StepCell(I, P[I], Dir);
      if Next[Dir][I] <> P[I] then Moved := True;
      if Next[Dir][I] <> Prev[I] then Back := False;
      S := S + Dist[I, Next[Dir][I]];
    end;

    if Moved and not Back then
    begin
      J := Count;
      while (J > 0) and (Total[J - 1] > S) do
      begin
        Total[J] := Total[J - 1];
        Order[J] := Order[J - 1];
        Dec(J);
      end;
      Total[J] := S;
      Order[J] := Dir;
      Inc(Count);
    end;
  end;

  for K := 0 to Count - 1 do
    if Dfs(Next[Order[K]], P, Depth + 1) then Exit(True);

  Dfs := False;
end;

function SearchDfs: Integer;
var
  Start: Cells;
  I, H: Integer;
begin
  FillDist;
  SetLength(Table, 0);
  SetLength(Table, TableSize);   { with zeros: Rem = 0 means empty }

  for I := 0 to NumRobots - 1 do
    Start[I] := StartCell(I);

  H := 0;
  for I := 0 to NumRobots - 1 do
    if Dist[I, Start[I]] > H then H := Dist[I, Start[I]];

  Nodes := 0;
  Limit := H;
  while Limit <= MaxLimit do
  begin
    if Dfs(Start, Start, 0) then Exit(Limit);
    Inc(Limit);
  end;

  SearchDfs := -1;
end;

function Part2: Integer;
var
  Steps: Integer;
begin
  SplitMazes;
  Write(NumRobots, 'x', Size, ', ');
  if KeyBits <= MaxKeyBits then
  begin
    Steps := SearchBfs;
    Write('BFS ', Steps, ' (', States, ' states)');
  end
  else
  begin
    Steps := SearchDfs;
    Write('DFS ', Steps, ' (', Nodes, ' nodes)');
  end;
  Part2 := Steps;
end;

{ ---------------------------------------------------------------------- }

{ Called once for each board. }
procedure Process;
var
  N: Integer;
begin
  Write('Grid ', GridNum, ': ');
  N := Part1;
  Write('part 1 ', N, ', part 2 ');
  Product1 := Product1 * N;
  N := Part2;
  WriteLn;
  Product2 := Product2 * N;
end;

begin
  if ParamCount >= 1 then
    Assign(T, ParamStr(1))
  else
    Assign(T, 'day10.txt');
  Reset(T);

  GridNum := 0;
  Product1 := 1;
  Product2 := 1;
  while ReadGrid do
  begin
    Inc(GridNum);
    Process;
  end;
  Close(T);

  WriteLn('Part 1: ', Product1:0:0);
  WriteLn('Part 2: ', Product2:0:0);
end.
