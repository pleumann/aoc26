program Day10P2;

{ Day 10, part 2, for the ZX Spectrum Next (pasta80), with paging.
  Breadth-first search with a bound and a
  lower limit from shortest common supersequences (SCS).

  A grid consists of n mazes of the same size next to each other, one per
  robot, separated by a column of '#'. Start ('@') top left, target ('S')
  bottom right. All robots get the same commands, one that runs into a wall
  stays where it is.

  The mazes are trees. The direct path from start to target gives a word of
  commands, and every other path to the target contains it as a subsequence.
  So each solution is a common supersequence of all path words, and the
  shortest of these (SCS) is a lower limit. For a state in between, what
  counts is the rest of the word from the junction at which a robot has left
  its path (Proj = position of the junction on the path).

  Robots with the same path word share one word; only the one that is
  furthest behind counts. For each pair of words there is a table with the
  SCS length of all pairs of rests; the lower limit of a state is the maximum
  over all pairs and over the individual distances.

  The breadth-first search drops states with round + lower limit > bound.
  The bound begins with the lower limit of the start and grows by 1 until the
  target is found.

  Memory (8K pages, mapped one at a time into slot 7, so compile with
  --end $DFFF; the version for the Mac is day10all.pas):
  - FirstPage..TableLast: hash set of the states seen, two lists (old and
    new round), then the pair tables
  - InfoPage..: 32 bytes per cell, see "Cell infos"
  - QueuePage: queue for the preparation
  - CellPosPage: CellPos (only needed for the preparation)
  - CellPage, CellPage + 1: CellNo }

{$m 2048}       { no recursion; the largest chunks are strings }

{$i layer2.pas}
{$i advent.pas}

const
  MaxNo = 8191;         { CellNo: robots x positions, at most 8192 }
  MaxCellPos = 2399;    { CellPos: robots x cells, at most 2400 }
  MaxRobot = 14;        { at most 15 robots }
  MaxWordTotal = 999;   { all path words together, day10.txt: 776 }
  MaxPair = 104;        { at most 15 * 14 / 2 pairs of words }
  MaxRow = 1023;        { table rows of all pairs together }
  MaxLimit = 30000;     { bound, at most }

  FirstPage = 32;       { hash set, lists, tables from here }
  TableLast = 113;      { last page for these }
  CellPosPage = 114;    { CellPos, 2 bytes per entry }
  InfoPage = 115;       { Cell infos in pages 115 to 124 }
  QueuePage = 125;      { Queue }
  CellPage = 126;       { CellNo in pages 126 and 127 }

  HashSize = 16384;     { Slots in the hash set }
  HashMask = 16383;
  HashFull = 12288;     { 75 percent }
  ListPages = 4;        { Pages per list }

  { Cell infos: offsets in the 32 byte entry of a cell }
  OwnDist = 6;          { Distance of the cell to the target }
  OwnProj = 14;         { Proj of the cell }

  StartChar = '@';
  TargetChar = 'S';

  MapTop = 88;          { Drawing area below the table: }
  MapHeight = 104;      { pixel rows 88 to 191 }

  InputFile = '../day10.txt';

type
  TWindow = array[0..8191] of Byte;
  PWindow = ^TWindow;
  Cells = array[0..MaxRobot] of Integer;

  { Counters up to 327 million without Real }

var
  T: Text;
  GridNum: Integer;
  Product: Real;

  PosCount: Integer;
  NumCells: Integer;
  PosBase: array[0..MaxRobot] of Integer;     { I * PosCount }
  CellBase: array[0..MaxRobot] of Integer;    { I * NumCells }
  NumRobots: Integer;
  Size, Stride: Integer;
  Delta: array[0..3] of Integer;              { left, right, up, down }
  BorderColor: Integer;

{ Next border color, 1 (blue) to 6 (yellow). Indicates a new attempt.      }
procedure NextBorder;
begin
  BorderColor := BorderColor mod 6 + 1;
  Border(BorderColor);
end;

{ ---------------------------------------------------------------------- }
{ Paging: Win always points to the page mapped last, CurPage.             }
{ ---------------------------------------------------------------------- }

var
  Win: PWindow;
  CurPage: Integer;
  OrigPage: Byte;

procedure MapPage(Page: Integer);
begin
  if Page <> CurPage then
  begin
    SetMemPage(7, Page);
    CurPage := Page;
  end;
end;

procedure InitPaging;
begin
  OrigPage := GetMemPage(7);
  Win := Ptr($E000);
  CurPage := -1;
end;

procedure DonePaging;
begin
  SetMemPage(7, OrigPage);
end;

{ 2 byte value at offset Off of the mapped page. }
function GetW(Off: Integer): Integer;
begin
  GetW := Win^[Off] or (Win^[Off + 1] shl 8);
end;

procedure SetW(Off, V: Integer);
begin
  Win^[Off] := V and 255;
  Win^[Off + 1] := (V shr 8) and 255;
end;

{ CellNo[K]: 2 bytes per entry, 4096 entries per page. }
function GetCellNo(K: Integer): Integer;
begin
  if K >= 4096 then
  begin
    MapPage(CellPage + 1);
    GetCellNo := GetW((K - 4096) shl 1);
  end
  else
  begin
    MapPage(CellPage);
    GetCellNo := GetW(K shl 1);
  end;
end;

procedure SetCellNo(K, V: Integer);
begin
  if K >= 4096 then
  begin
    MapPage(CellPage + 1);
    SetW((K - 4096) shl 1, V);
  end
  else
  begin
    MapPage(CellPage);
    SetW(K shl 1, V);
  end;
end;

{ CellPos[K] = position of cell K = I * NumCells + C, in CellPosPage.  }
function GetCellPos(K: Integer): Integer;
begin
  MapPage(CellPosPage);
  GetCellPos := GetW(K shl 1);
end;

procedure SetCellPos(K, V: Integer);
begin
  MapPage(CellPosPage);
  SetW(K shl 1, V);
end;

procedure Fail(S: String);
begin
  WriteLn('Map ', GridNum, ': ', S);
  DonePaging;
  Halt;
end;

{ ---------------------------------------------------------------------- }
{ Reading: The lines go directly into CellNo.                             }
{ ---------------------------------------------------------------------- }

{ Enters the line S as local row Y of all mazes: for now -1 for wall and 0
  for free, NumberCells then assigns the numbers. }
procedure AddRow(var S: String; Y: Integer);
var
  I, X, X0: Integer;
  C: Char;
begin
  if Y > Size + 1 then Fail('too many rows');
  if Length(S) <> NumRobots * (Size + 1) + 1 then Fail('width differs');

  for I := 0 to NumRobots - 1 do
  begin
    X0 := 1 + I * (Size + 1);
    for X := 0 to Size + 1 do
    begin
      C := S[X0 + X];
      if C = '#' then
        SetCellNo(I * PosCount + Y * Stride + X, -1)
      else
      begin
        SetCellNo(I * PosCount + Y * Stride + X, 0);
        if (X = 0) or (Y = 0) or (X = Size + 1) or (Y = Size + 1) then
          Fail('outer wall open');
        if (C = StartChar) <> ((X = 1) and (Y = 1)) then
          Fail('@ not top left');
        if (C = TargetChar) <> ((X = Size) and (Y = Size)) then
          Fail('S not bottom right');
      end;
    end;
  end;
end;

{ Reads the next grid. False if there are no more. }
function ReadGrid: Boolean;
var
  First, S: String;
  Y, I, Cols: Integer;
begin
  First := '';
  while (First = '') and not Eof(T) do
    ReadLn(T, First);
  if First = '' then Exit(False);

  Cols := Length(First);
  if Eof(T) then Fail('only one row');
  ReadLn(T, S);
  if Length(S) <> Cols then Fail('width differs');

  NumRobots := 0;
  for I := 1 to Length(S) do
    if S[I] = StartChar then Inc(NumRobots);
  if NumRobots = 0 then Fail('no @');
  if NumRobots > MaxRobot + 1 then Fail('too many mazes');
  if (Cols - 1) mod NumRobots <> 0 then Fail('width does not fit');

  Size := (Cols - 1) div NumRobots - 1;
  Stride := Size + 2;
  PosCount := Stride * Stride;
  if NumRobots * PosCount > MaxNo + 1 then Fail('mazes too large');

  AddRow(First, 0);
  AddRow(S, 1);
  Y := 2;
  S := 'x';
  while not Eof(T) and (S <> '') do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      AddRow(S, Y);
      Inc(Y);
    end;
  end;
  if Y <> Stride then Fail('maze not square');

  ReadGrid := True;
end;

{ Numbers the free cells of each maze. NumCells is the largest count (in
  these inputs all mazes have the same number). }
procedure NumberCells;
var
  I, P, N, Base: Integer;
begin
  NumCells := 0;
  for I := 0 to NumRobots - 1 do
  begin
    N := 0;
    for P := 0 to PosCount - 1 do
      if GetCellNo(I * PosCount + P) >= 0 then Inc(N);
    if N > NumCells then NumCells := N;
  end;
  if NumRobots * NumCells > MaxCellPos + 1 then Fail('too many cells');

  for I := 0 to NumRobots - 1 do
  begin
    N := 0;
    Base := I * PosCount;
    for P := 0 to PosCount - 1 do
      if GetCellNo(Base + P) >= 0 then
      begin
        SetCellNo(Base + P, N);
        SetCellPos(I * NumCells + N, P);
        Inc(N);
      end;
  end;

  for I := 0 to NumRobots - 1 do
  begin
    PosBase[I] := I * PosCount;
    CellBase[I] := I * NumCells;
  end;
end;

{ Cell of robot I after a step from cell C in direction Dir. }
function StepCell(I, C, Dir: Integer): Integer;
var
  D: Integer;
begin
  D := GetCellNo(PosBase[I] + GetCellPos(CellBase[I] + C) + Delta[Dir]);
  if D < 0 then
    StepCell := C              { Wall: stays where it is }
  else
    StepCell := D;
end;

function StartCell(I: Integer): Integer;
begin
  StartCell := GetCellNo(I * PosCount + Stride + 1);
end;

function GoalCell(I: Integer): Integer;
begin
  GoalCell := GetCellNo(I * PosCount + Size * Stride + Size);
end;

{ ---------------------------------------------------------------------- }
{ Cell infos: 32 bytes for cell K = I * NumCells + C, 256 cells per       }
{ page from InfoPage. For each direction Dir from byte Dir * 8: next      }
{ cell, its distance to the target and its Proj (2 bytes each). The free  }
{ bytes 6 and 14 hold distance and Proj of the cell itself.               }
{ ---------------------------------------------------------------------- }

{ Maps the page with the infos of robot I, cell C and returns the offset
  in it. }
function MapInfo(I, C: Integer): Integer;
var
  K: Integer;
begin
  K := CellBase[I] + C;
  MapPage(InfoPage + (K shr 8));
  MapInfo := (K and 255) shl 5;
end;

function GetOwn(I, C, Field: Integer): Integer;
begin
  GetOwn := GetW(MapInfo(I, C) + Field);
end;

procedure SetOwn(I, C, Field, V: Integer);
begin
  SetW(MapInfo(I, C) + Field, V);
end;

{ Queue in QueuePage, 2 bytes per entry. }
procedure QPut(Pos, V: Integer);
begin
  MapPage(QueuePage);
  SetW(Pos shl 1, V);
end;

function QGet(Pos: Integer): Integer;
begin
  MapPage(QueuePage);
  QGet := GetW(Pos shl 1);
end;

{ Breadth-first search over the cells of robot I, starting at all cells
  whose value Field is already set (the others have -1): each new cell gets
  the value of its predecessor plus Add. }
procedure Spread(I, Field, Add: Integer);
var
  Head, Tail, C, D, Dir, V: Integer;
begin
  Tail := 0;
  for C := 0 to NumCells - 1 do
    if GetOwn(I, C, Field) >= 0 then
    begin
      QPut(Tail, C);
      Inc(Tail);
    end;
  Head := 0;
  while Head < Tail do
  begin
    C := QGet(Head);
    Inc(Head);
    V := GetOwn(I, C, Field) + Add;
    for Dir := 0 to 3 do
    begin
      D := StepCell(I, C, Dir);
      if GetOwn(I, D, Field) < 0 then
      begin
        SetOwn(I, D, Field, V);
        QPut(Tail, D);
        Inc(Tail);
      end;
    end;
  end;
end;

{ ---------------------------------------------------------------------- }
{ Path words                                                              }
{ ---------------------------------------------------------------------- }

var
  NumWords, WordTop: Integer;
  WordOf: array[0..MaxRobot] of Integer;     { Word of robot I }
  WordStart, WordLen: array[0..MaxRobot] of Integer;
  WordDir: array[0..MaxWordTotal] of Byte;   { Commands 0..3 of all words }

{ For robot I: distances, path word and Proj. The word is then in WordDir
  from WordTop, its length is returned. }
function AnalyzeMaze(I: Integer): Integer;
var
  C, D, Dir, K, Len, Goal: Integer;
begin
  for C := 0 to NumCells - 1 do
  begin
    SetOwn(I, C, OwnDist, -1);
    SetOwn(I, C, OwnProj, -1);
  end;

  { Distance to the target }
  Goal := GoalCell(I);
  SetOwn(I, Goal, OwnDist, 0);
  Spread(I, OwnDist, 1);

  { Direct path: always to the neighbor with distance - 1 (in a tree there
    is exactly one). The path cells get their position as Proj. }
  C := StartCell(I);
  SetOwn(I, C, OwnProj, 0);
  Len := 0;
  while C <> Goal do
  begin
    K := -1;
    for Dir := 0 to 3 do
    begin
      D := StepCell(I, C, Dir);
      if GetOwn(I, D, OwnDist) = GetOwn(I, C, OwnDist) - 1 then K := Dir;
    end;
    if WordTop + Len > MaxWordTotal then Fail('words too long');
    WordDir[WordTop + Len] := K;
    Inc(Len);
    C := StepCell(I, C, K);
    SetOwn(I, C, OwnProj, Len);
  end;

  { Cells off the path inherit the position of their junction }
  Spread(I, OwnProj, 0);
  AnalyzeMaze := Len;
end;

{ Is the word from WordTop with length Len already word W? }
function SameWord(W, Len: Integer): Boolean;
var
  K: Integer;
begin
  if WordLen[W] <> Len then Exit(False);
  for K := 0 to Len - 1 do
    if WordDir[WordStart[W] + K] <> WordDir[WordTop + K] then Exit(False);
  SameWord := True;
end;

{ Determine the path words of all robots, merge equal ones. }
procedure FindWords;
var
  I, W, Len: Integer;
begin
  NumWords := 0;
  WordTop := 0;
  for I := 0 to NumRobots - 1 do
  begin
    Len := AnalyzeMaze(I);
    WordOf[I] := -1;
    for W := 0 to NumWords - 1 do
      if SameWord(W, Len) then WordOf[I] := W;
    if WordOf[I] < 0 then
    begin
      WordOf[I] := NumWords;
      WordStart[NumWords] := WordTop;
      WordLen[NumWords] := Len;
      WordTop := WordTop + Len;
      Inc(NumWords);
    end;
  end;
end;

{ Enters next cell, its distance and its Proj into the cell infos for each
  cell and each direction. }
procedure FillNeighbors;
var
  I, C, Dir, Off: Integer;
  N, ND, NP: array[0..3] of Integer;
begin
  for I := 0 to NumRobots - 1 do
    for C := 0 to NumCells - 1 do
    begin
      for Dir := 0 to 3 do
      begin
        N[Dir] := StepCell(I, C, Dir);
        ND[Dir] := GetOwn(I, N[Dir], OwnDist);
        NP[Dir] := GetOwn(I, N[Dir], OwnProj);
      end;
      Off := MapInfo(I, C);
      for Dir := 0 to 3 do
      begin
        SetW(Off, N[Dir]);
        SetW(Off + 2, ND[Dir]);
        SetW(Off + 4, NP[Dir]);
        Off := Off + 8;
      end;
    end;
end;

{ ---------------------------------------------------------------------- }
{ Pages for hash set and lists                                            }
{                                                                        }
{ A state takes 2^EntryShift bytes (the cell numbers of the robots, 1     }
{ byte each, or 2 if there are more than 255 cells). The hash set holds   }
{ each cell number plus 1, so that 0 can mean "free". HashSize slots      }
{ need 2^(EntryShift + 1) pages, then the two lists follow.               }
{ ---------------------------------------------------------------------- }

var
  CellBytes, EntryShift, PerPageShift, PerPageMask: Integer;
  HashPages, ListCap: Integer;
  ListBase: array[0..1] of Integer;
  TableFirst: Integer;

procedure SetupPages;
begin
  if NumCells > 255 then CellBytes := 2 else CellBytes := 1;
  EntryShift := 0;
  while (1 shl EntryShift) < NumRobots * CellBytes do Inc(EntryShift);
  PerPageShift := 13 - EntryShift;               { Entries per page }
  PerPageMask := (1 shl PerPageShift) - 1;
  HashPages := 2 shl EntryShift;
  ListBase[0] := FirstPage + HashPages;
  ListBase[1] := ListBase[0] + ListPages;
  ListCap := ListPages shl PerPageShift;
  TableFirst := ListBase[1] + ListPages;
  if TableFirst > TableLast then Fail('no pages for tables');
end;

{ Maps the page with entry E from page Base, returns the offset.         }
function MapEntry(Base, E: Integer): Integer;
begin
  MapPage(Base + (E shr PerPageShift));
  MapEntry := (E and PerPageMask) shl EntryShift;
end;

function GetCellAt(Off, I: Integer): Integer;
begin
  if CellBytes = 1 then
    GetCellAt := Win^[Off + I]
  else
    GetCellAt := GetW(Off + I + I);
end;

procedure SetCellAt(Off, I, V: Integer);
begin
  if CellBytes = 1 then
    Win^[Off + I] := V
  else
    SetW(Off + I + I, V);
end;

{ ---------------------------------------------------------------------- }
{ Pair tables: For word pair P (words PairA, PairB), row I, column J      }
{ holds the SCS length of the rests from I and J (2 bytes). Each row is   }
{ completely within one page; RowPage/RowOff tell where.                  }
{ ---------------------------------------------------------------------- }

var
  NumPairs, NumRows: Integer;
  PairA, PairB, PairRow: array[0..MaxPair] of Integer;
  RowPage: array[0..MaxRow] of Byte;
  RowOff: array[0..MaxRow] of Integer;
  TPage, TOff: Integer;          { next free space for rows }

function TabAddr(P, I, J: Integer): Integer;
var
  R: Integer;
begin
  R := PairRow[P] + I;
  MapPage(RowPage[R]);
  TabAddr := RowOff[R] + J + J;
end;

function TabGet(P, I, J: Integer): Integer;
begin
  TabGet := GetW(TabAddr(P, I, J));
end;

{ Allocate rows for pair P and fill the table backwards: If one word is at
  its end, the rest of the other remains; if the next letters are equal, both
  advance; otherwise the better of the two. }
procedure FillPair(P: Integer);
var
  A, B, LA, LB, I, J, V, W, RowBytes: Integer;
begin
  A := PairA[P];
  B := PairB[P];
  LA := WordLen[A];
  LB := WordLen[B];
  RowBytes := (LB + 1) * 2;
  if RowBytes > 8192 then Fail('word too long');

  PairRow[P] := NumRows;
  for I := 0 to LA do
  begin
    if NumRows > MaxRow then Fail('too many table rows');
    if TOff + RowBytes > 8192 then
    begin
      Inc(TPage);
      TOff := 0;
    end;
    if TPage > TableLast then Fail('tables too large');
    RowPage[NumRows] := TPage;
    RowOff[NumRows] := TOff;
    TOff := TOff + RowBytes;
    Inc(NumRows);
  end;

  for I := LA downto 0 do
    for J := LB downto 0 do
    begin
      if I = LA then
        V := LB - J
      else if J = LB then
        V := LA - I
      else if WordDir[WordStart[A] + I] = WordDir[WordStart[B] + J] then
        V := TabGet(P, I + 1, J + 1) + 1
      else
      begin
        V := TabGet(P, I + 1, J);
        W := TabGet(P, I, J + 1);
        if W < V then V := W;
        V := V + 1;
      end;
      SetW(TabAddr(P, I, J), V);
    end;
end;

procedure BuildPairs;
var
  A, B: Integer;
begin
  NumPairs := 0;
  NumRows := 0;
  TPage := TableFirst;
  TOff := 0;
  for A := 0 to NumWords - 1 do
    for B := A + 1 to NumWords - 1 do
    begin
      PairA[NumPairs] := A;
      PairB[NumPairs] := B;
      FillPair(NumPairs);
      Inc(NumPairs);
    end;
end;

{ Lower limit from the pair tables; Least[W] is the smallest Proj of the
  robots with word W. Stops as soon as Over is exceeded. }
function PairBound(var Least: Cells; H, Over: Integer): Integer;
var
  P, V: Integer;
begin
  P := 0;
  while (P < NumPairs) and (H <= Over) do
  begin
    V := TabGet(P, Least[PairA[P]], Least[PairB[P]]);
    if V > H then H := V;
    Inc(P);
  end;
  PairBound := H;
end;

{ ---------------------------------------------------------------------- }
{ Breadth-first search with bound                                         }
{ ---------------------------------------------------------------------- }

var
  SeenCount: Integer;
  { Next cells, their distance and Proj, by direction and robot }
  Nx, ND, NP: array[0..3] of Cells;
  Least: Cells;

{ Enters state Q into the hash set. False if it was already there.      }
function Insert(var Q: Cells): Boolean;
var
  H, I, Off: Integer;
  Same: Boolean;
begin
  H := 0;
  for I := 0 to NumRobots - 1 do
    H := ((H shl 5) xor (H shr 9) xor Q[I]) and HashMask;

  repeat
    Off := MapEntry(FirstPage, H);
    if GetCellAt(Off, 0) = 0 then
    begin
      for I := 0 to NumRobots - 1 do
        SetCellAt(Off, I, Q[I] + 1);
      Inc(SeenCount);
      if SeenCount > HashFull then Fail('hash set full');
      Exit(True);
    end;
    Same := True;
    I := 0;
    while Same and (I < NumRobots) do
    begin
      Same := GetCellAt(Off, I) = Q[I] + 1;
      Inc(I);
    end;
    if Same then Exit(False);
    H := (H + 1) and HashMask;
  until False;
end;

procedure ListPut(List, E: Integer; var Q: Cells);
var
  I, Off: Integer;
begin
  if E >= ListCap then Fail('list full');
  Off := MapEntry(ListBase[List], E);
  for I := 0 to NumRobots - 1 do
    SetCellAt(Off, I, Q[I]);
end;

procedure ListGet(List, E: Integer; var Q: Cells);
var
  I, Off: Integer;
begin
  Off := MapEntry(ListBase[List], E);
  for I := 0 to NumRobots - 1 do
    Q[I] := GetCellAt(Off, I);
end;

{ Lower limit for the start state (from its own cell infos). }
function StartBound: Integer;
var
  I, W, H, V: Integer;
begin
  H := 0;
  for W := 0 to NumWords - 1 do Least[W] := MaxLimit;
  for I := 0 to NumRobots - 1 do
  begin
    V := GetOwn(I, StartCell(I), OwnDist);
    if V > H then H := V;
    V := GetOwn(I, StartCell(I), OwnProj);
    W := WordOf[I];
    if V < Least[W] then Least[W] := V;
  end;
  StartBound := PairBound(Least, H, MaxLimit);
end;

{ Smallest number of steps with at most Limit steps, otherwise -1. }
function SearchBfs(Limit: Integer): Integer;
var
  P: Cells;
  Cur, CurLen, NxtLen, E, Rnd, Dir, I, W, H, Off: Integer;
  Moved, Done: Boolean;
begin
  for I := 0 to HashPages - 1 do
  begin
    MapPage(FirstPage + I);
    FillChar(Win^, 8192, 0);
  end;
  SeenCount := 0;

  Done := True;
  for I := 0 to NumRobots - 1 do
  begin
    P[I] := StartCell(I);
    if P[I] <> GoalCell(I) then Done := False;
  end;
  if Done then Exit(0);
  if Insert(P) then;
  ListPut(0, 0, P);
  Cur := 0;
  CurLen := 1;

  Rnd := 0;
  while CurLen > 0 do
  begin
      Inc(Rnd);
    if CounterDue then ShowCounter(18, 5 + GridNum, 5, Rnd);
    NxtLen := 0;
    for E := 0 to CurLen - 1 do
    begin
      ListGet(Cur, E, P);

      { First all next cells from the cell infos (one page per robot), then
        lower limit, hash set and list }
      for I := 0 to NumRobots - 1 do
      begin
        Off := MapInfo(I, P[I]);
        for Dir := 0 to 3 do
        begin
          Nx[Dir][I] := GetW(Off);
          ND[Dir][I] := GetW(Off + 2);
          NP[Dir][I] := GetW(Off + 4);
          Off := Off + 8;
        end;
      end;

      for Dir := 0 to 3 do
      begin
        Moved := False;
        H := 0;
        for W := 0 to NumWords - 1 do Least[W] := MaxLimit;
        for I := 0 to NumRobots - 1 do
        begin
          if Nx[Dir][I] <> P[I] then Moved := True;
          if ND[Dir][I] > H then H := ND[Dir][I];
          W := WordOf[I];
          if NP[Dir][I] < Least[W] then Least[W] := NP[Dir][I];
        end;

        if Moved and (Rnd + H <= Limit) then
          if Rnd + PairBound(Least, H, Limit - Rnd) <= Limit then
            if Insert(Nx[Dir]) then
            begin
              if H = 0 then Exit(Rnd);      { all at the target }
              ListPut(1 - Cur, NxtLen, Nx[Dir]);
              Inc(NxtLen);
            end;
      end;
    end;

    Cur := 1 - Cur;
    CurLen := NxtLen;
  end;

  SearchBfs := -1;
end;

{ ---------------------------------------------------------------------- }

{ Paints the maze as large as possible into the drawing area: walls cyan,
  starts green, targets red. }
procedure DrawMap;
var
  I, X, Y, Cols, Scale, MapX, MapY, PX, PY: Integer;
begin
  TextColor(7);
  Rect(0, MapTop, 255, 191, True);

  Cols := NumRobots * (Size + 1) + 1;
  Scale := 256 div Cols;
  if MapHeight div Stride < Scale then Scale := MapHeight div Stride;
  MapX := (256 - Cols * Scale) div 2;
  MapY := MapTop + (MapHeight - Stride * Scale) div 2;

  for I := 0 to NumRobots - 1 do
    for Y := 0 to Size + 1 do
      for X := 0 to Size + 1 do
      begin
        L2Ink := L2Normal[7];
        if GetCellNo(PosBase[I] + Y * Stride + X) < 0 then
          L2Ink := L2Normal[5]
        else if (X = 1) and (Y = 1) then
          L2Ink := L2Normal[4]
        else if (X = Size) and (Y = Size) then
          L2Ink := L2Normal[2];

        PX := MapX + (I * (Size + 1) + X) * Scale;
        PY := MapY + Y * Scale;
        Rect(PX, PY, PX + Scale - 1, PY + Scale - 1, True);
      end;

  TextColor(0);
end;

procedure Process;
var
  Steps, Limit: Integer;
  GridTime: Real;
begin
  GridTime := Frames;

  GotoXY(1, 5 + GridNum);
  Write(GridNum:3, ' ', NumRobots * (Size + 1) + 1, 'x', Stride);
  GotoXY(11, 5 + GridNum);
  Write(NumRobots:6);

  Delta[0] := -1;
  Delta[1] := 1;
  Delta[2] := -Stride;
  Delta[3] := Stride;
  NumberCells;
  DrawMap;
  FindWords;
  FillNeighbors;
  SetupPages;
  BuildPairs;

  Limit := StartBound;
  repeat
    NextBorder;
    Steps := SearchBfs(Limit);
    Inc(Limit);
  until (Steps >= 0) or (Limit > MaxLimit);
  if Steps < 0 then Fail('no solution');

  ShowCounter(18, 5 + GridNum, 5, Steps);
  Write((Frames - GridTime) / 50:7:1);

  Product := Product * Steps;
end;

var
  Time: Real;
  S: String[12];

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.10');

  Time := Frames;

  GotoXY(1, 3); Write('Part 2: n/a');
  GotoXY(1, 5); Write('Map Size  Robots Steps   Time');

  OpenInput(T, InputFile);
  InitPaging;

  GridNum := 0;
  Product := 1;
  BorderColor := 0;
  while ReadGrid do
  begin
    Inc(GridNum);
    Process;
  end;
  Close(T);

  DonePaging;
  Border(7);

  GotoXY(9, 3); Write(Product:0:0);

  Str((Frames - Time) / 50:0:1, S);
  Title('AoC 2026.10 [' + S + 's]');

  ReadKey;
end.
