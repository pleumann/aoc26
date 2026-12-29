program Day12Fpc;

{ Free Pascal version of day12.pas: buffer for Bfs large enough for the
  lowest recursive level of the input (361 x 361), Dist as LongInt. }

const
  { day12.txt: 36 rooms of 19 x 19, day12a.txt: 4 rooms of 5 x 5 }
  MaxRooms = 40;
  MaxSize = 19;
  { Search buffer for Bfs: one mundane room, or one room of the lowest
    recursive level (Size * Size) }
  MaxBig = 361;
  MaxCells = MaxBig * MaxBig;
  MaxOpenings = 4 * MaxBig;

  { Pairs of openings, index into Cost }
  NS = 1; WE = 2; NW = 3; NE = 4; SW = 5; SE = 6;
  PairName: array[1..6] of String[2] = ('NS', 'WE', 'NW', 'NE', 'SW', 'SE');

type
  Grid = array[1..MaxSize, 1..MaxSize] of Char;

var
  { Rooms 1..NumRooms, both forms Size x Size, row first: [Room][Y, X] }
  Recursive, Mundane: array[1..MaxRooms] of Grid;
  { Shortest path inside the mundane form between two openings, in steps
    from opening cell to opening cell; -1 = not connected }
  Cost: array[1..MaxRooms, 1..6] of Integer;
  RoomName: array[1..MaxRooms] of Char;      { room number -> name }
  RoomIndex: array[Char] of Byte;            { name -> room number, 0 = none }
  NumRooms, Size: Integer;

  { Bfs works on Buf[1..N, 1..N] }
  Buf: array[1..MaxBig, 1..MaxBig] of Char;
  N: Integer;
  LastTail: LongInt;      { cells Bfs reached last time, QY/QX[1..LastTail] }
  Dist: array[1..MaxBig, 1..MaxBig] of LongInt;
  QY, QX: array[1..MaxCells] of Word;

procedure Error(S: String);
begin
  WriteLn(S);
  Halt;
end;

(* Sets all of Dist to -1. Call after filling Buf, before the first Bfs. *)
procedure ClearDist;
var
  Y, X: Integer;
begin
  for Y := 1 to N do
    for X := 1 to N do
      Dist[Y, X] := -1;
  LastTail := 0;
end;

(* Breadth-first search in Buf[1..N, 1..N] from (Y0, X0): Dist holds the
   number of steps to each cell, -1 for walls and unreachable cells. Only
   the cells reached by the previous Bfs are reset, so the cost is the
   size of the reached area, not N * N. *)
procedure Bfs(Y0, X0: Integer);
var
  Head, Tail: LongInt;
  Y, X: Integer;
  D: LongInt;

  procedure Visit(Y, X: Integer);
  begin
    if (Y >= 1) and (Y <= N) and (X >= 1) and (X <= N) then
      if (Buf[Y, X] = '.') and (Dist[Y, X] < 0) then
      begin
        Dist[Y, X] := D + 1;
        Inc(Tail);
        QY[Tail] := Y;
        QX[Tail] := X;
      end;
  end;

begin
  for Head := 1 to LastTail do Dist[QY[Head], QX[Head]] := -1;

  Dist[Y0, X0] := 0;
  QY[1] := Y0;
  QX[1] := X0;
  Head := 1;
  Tail := 1;

  while Head <= Tail do
  begin
    Y := QY[Head];
    X := QX[Head];
    D := Dist[Y, X];
    Inc(Head);
    Visit(Y - 1, X);
    Visit(Y + 1, X);
    Visit(Y, X - 1);
    Visit(Y, X + 1);
  end;

  LastTail := Tail;
end;

(* Fills Cost[R] from Mundane[R]. The openings are the middle cells of the
   walls (checked for day12.txt and day12a.txt). *)
procedure ComputeCosts(R: Integer);
var
  Mid, Y, X: Integer;
begin
  N := Size;
  for Y := 1 to Size do
    for X := 1 to Size do
      Buf[Y, X] := Mundane[R][Y, X];
  ClearDist;

  Mid := Size div 2 + 1;

  Bfs(1, Mid);                        { from N }
  Cost[R, NS] := Dist[Size, Mid];
  Cost[R, NW] := Dist[Mid, 1];
  Cost[R, NE] := Dist[Mid, Size];

  Bfs(Mid, 1);                        { from W }
  Cost[R, WE] := Dist[Mid, Size];
  Cost[R, SW] := Dist[Size, Mid];

  Bfs(Size, Mid);                     { from S }
  Cost[R, SE] := Dist[Mid, Size];
end;

(* Reads all room definitions. Each one is a line 'Room "X":', then Size
   rows of the recursive grid, then Size rows of the mundane grid. Empty
   lines are ignored. Size is taken from the first grid row; all rooms
   must have the same size. *)
procedure Load(FileName: String);
var
  T: Text;
  S: String;
  C: Char;
  Row, X: Integer;     { grid rows read for the current room, 0..2 * Size }
begin
  for C := #0 to #255 do RoomIndex[C] := 0;
  NumRooms := 0;
  Size := 0;
  Row := 0;

  Assign(T, FileName);
  Reset(T);

  while not Eof(T) do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      if Copy(S, 1, 5) = 'Room ' then
      begin
        if (NumRooms > 0) and (Row <> 2 * Size) then
          Error('Room ' + RoomName[NumRooms] + ' incomplete');
        if NumRooms >= MaxRooms then Error('Too many rooms');
        C := S[7];
        if RoomIndex[C] <> 0 then Error('Room ' + C + ' defined twice');
        Inc(NumRooms);
        RoomName[NumRooms] := C;
        RoomIndex[C] := NumRooms;
        Row := 0;
      end
      else
      begin
        if NumRooms = 0 then Error('Grid before first room');
        if Size = 0 then
        begin
          Size := Length(S);
          if Size > MaxSize then Error('Rooms too large');
          if not Odd(Size) then Error('Room size must be odd');
        end;
        if Length(S) <> Size then Error('Wrong row length: ' + S);
        if Row >= 2 * Size then
          Error('Room ' + RoomName[NumRooms] + ' has too many rows');

        Inc(Row);
        for X := 1 to Size do
          if Row <= Size then
            Recursive[NumRooms][Row, X] := S[X]
          else
            Mundane[NumRooms][Row - Size, X] := S[X];

        if Row = 2 * Size then ComputeCosts(NumRooms);
      end;
    end;
  end;

  Close(T);

  if (NumRooms > 0) and (Row <> 2 * Size) then
    Error('Room ' + RoomName[NumRooms] + ' incomplete');
end;

(* Test output: recursive form and costs of room R. *)
procedure Dump(R: Integer);
var
  X, Y, P: Integer;
begin
  WriteLn('Room ', RoomName[R], ':');
  for Y := 1 to Size do
  begin
    for X := 1 to Size do Write(Recursive[R][Y, X]);
    WriteLn;
  end;
  for P := 1 to 6 do Write(PairName[P], '=', Cost[R, P], ' ');
  WriteLn;
end;

(* Room number used at position (Y, X) of the recursive form of room R;
   stops with an error if that name is not defined. *)
function Sub(R, Y, X: Integer): Integer;
var
  Q: Integer;
begin
  Q := RoomIndex[Recursive[R][Y, X]];
  if Q = 0 then
    Error('Room ' + RoomName[R] + ' uses unknown room ' + Recursive[R][Y, X]);
  Sub := Q;
end;

(* Writes every room with one level of mundane replacements to FileName:
   each name in the recursive form is replaced by the mundane form of that
   room, giving Size * Size rows and columns per room. Same layout as the
   input: 'Room "X":', empty line, grid, two empty lines between rooms. *)
procedure WriteLevel(FileName: String);
var
  F: Text;
  R, Y, X, YY, XX, Q: Integer;
begin
  Assign(F, FileName);
  Rewrite(F);

  for R := 1 to NumRooms do
  begin
    if R > 1 then
    begin
      WriteLn(F);
      WriteLn(F);
    end;
    WriteLn(F, 'Room "', RoomName[R], '":');
    WriteLn(F);

    for Y := 1 to Size do
      for YY := 1 to Size do
      begin
        for X := 1 to Size do
        begin
          Q := Sub(R, Y, X);
          for XX := 1 to Size do Write(F, Mundane[Q][YY, XX]);
        end;
        WriteLn(F);
      end;
  end;

  Close(F);
end;

const
  MaxValues = 1000;

(* Like LevelCosts, but only a summary for room R: number of openings,
   connected pairs, and each cost value that occurs with its count. *)
procedure LevelSummary(R: Integer);
var
  Y, X, YY, XX, Q, I, J, K, NumOpen, NumValues: Integer;
  Connected: LongInt;
  OY, OX: array[1..MaxOpenings] of Word;
  Value, Count: array[1..MaxValues] of LongInt;
  D, T: LongInt;

  procedure AddIfOpen(Y, X: Integer);
  begin
    if Buf[Y, X] = '.' then
    begin
      Inc(NumOpen);
      OY[NumOpen] := Y;
      OX[NumOpen] := X;
    end;
  end;

begin
  N := Size * Size;
  if N > MaxBig then Error('Level too large for Buf');

  for Y := 1 to Size do
    for X := 1 to Size do
    begin
      Q := Sub(R, Y, X);
      for YY := 1 to Size do
        for XX := 1 to Size do
          Buf[(Y - 1) * Size + YY, (X - 1) * Size + XX] := Mundane[Q][YY, XX];
    end;
  ClearDist;

  NumOpen := 0;
  for X := 1 to N do AddIfOpen(1, X);
  for Y := 2 to N - 1 do AddIfOpen(Y, N);
  for X := 1 to N do AddIfOpen(N, X);
  for Y := 2 to N - 1 do AddIfOpen(Y, 1);

  Connected := 0;
  NumValues := 0;
  for I := 1 to NumOpen - 1 do
  begin
    Bfs(OY[I], OX[I]);
    for J := I + 1 to NumOpen do
    begin
      D := Dist[OY[J], OX[J]];
      if D >= 0 then
      begin
        Inc(Connected);
        K := 1;
        while (K <= NumValues) and (Value[K] <> D) do Inc(K);
        if K > NumValues then
        begin
          if NumValues >= MaxValues then Error('Too many cost values');
          Inc(NumValues);
          Value[K] := D;
          Count[K] := 0;
        end;
        Inc(Count[K]);
      end;
    end;
  end;

  { Sort the values ascending, insertion sort }
  for I := 2 to NumValues do
  begin
    J := I;
    while (J > 1) and (Value[J - 1] > Value[J]) do
    begin
      T := Value[J]; Value[J] := Value[J - 1]; Value[J - 1] := T;
      T := Count[J]; Count[J] := Count[J - 1]; Count[J - 1] := T;
      Dec(J);
    end;
  end;

  Write('Room ', RoomName[R], ': ', NumOpen, ' openings, ',
    LongInt(NumOpen) * (NumOpen - 1) div 2, ' pairs, ', Connected,
    ' connected; costs:');
  for K := 1 to NumValues do Write(' ', Value[K], 'x', Count[K]);
  WriteLn;
end;

(* Costs for room R on the lowest recursive level (the content of the
   file WriteLevel writes): Buf := room R with mundane replacements,
   N = Size * Size. Openings are all free cells on the outer border, in
   the order N (left to right), E (top to bottom), S (left to right),
   W (top to bottom). For each pair of openings one line
   '(Y,X)-(Y,X): steps', -1 = not connected. *)
procedure LevelCosts(R: Integer);
var
  Y, X, YY, XX, Q, I, J, NumOpen: Integer;
  Unconnected: LongInt;
  OY, OX: array[1..MaxOpenings] of Word;

  procedure AddIfOpen(Y, X: Integer);
  begin
    if Buf[Y, X] = '.' then
    begin
      Inc(NumOpen);
      OY[NumOpen] := Y;
      OX[NumOpen] := X;
    end;
  end;

begin
  N := Size * Size;
  if N > MaxBig then Error('Level too large for Buf');

  for Y := 1 to Size do
    for X := 1 to Size do
    begin
      Q := Sub(R, Y, X);
      for YY := 1 to Size do
        for XX := 1 to Size do
          Buf[(Y - 1) * Size + YY, (X - 1) * Size + XX] := Mundane[Q][YY, XX];
    end;
  ClearDist;

  NumOpen := 0;
  for X := 1 to N do AddIfOpen(1, X);
  for Y := 2 to N - 1 do AddIfOpen(Y, N);
  for X := 1 to N do AddIfOpen(N, X);
  for Y := 2 to N - 1 do AddIfOpen(Y, 1);

  WriteLn('Room ', RoomName[R], ': ', NumOpen, ' openings, ',
    LongInt(NumOpen) * (NumOpen - 1) div 2, ' pairs');

  Unconnected := 0;
  for I := 1 to NumOpen - 1 do
  begin
    Bfs(OY[I], OX[I]);
    for J := I + 1 to NumOpen do
    begin
      WriteLn('(', OY[I], ',', OX[I], ')-(', OY[J], ',', OX[J], '): ',
        Dist[OY[J], OX[J]]);
      if Dist[OY[J], OX[J]] < 0 then Inc(Unconnected);
    end;
  end;

  WriteLn(Unconnected, ' pairs not connected');
  WriteLn;
end;

(* ---- Any level, brute force on the fully expanded room ----------------

   Level L of room R: the recursive form of R expanded L - 1 times, then
   every room replaced by its mundane form. Level 1 = the lowest recursive
   level as in LevelSummary, side Size^2; level 2 = side Size^3. The grid
   lives in dynamic arrays, cell (Y, X) (1-based) at index (Y-1) * BigN + X-1. *)

var
  BigN: LongInt;
  BigBuf: array of Char;
  BigDist: array of LongInt;
  BigQ: array of LongInt;
  BigLast: LongInt;     { cells reached by the last BigBfs, BigQ[0..BigLast-1] }

(* Places room Q at depth D with its top left cell at index (Y0, X0),
   0-based: D = 0 is the mundane form, D > 0 the recursive form with every
   name placed at depth D - 1. Block = side length of the placed room. *)
procedure Place(Q, D: Integer; Y0, X0, Block: LongInt);
var
  Y, X: Integer;
  Sub_: LongInt;
begin
  if D = 0 then
  begin
    for Y := 1 to Size do
      for X := 1 to Size do
        BigBuf[(Y0 + Y - 1) * BigN + X0 + X - 1] := Mundane[Q][Y, X];
  end
  else
  begin
    Sub_ := Block div Size;
    for Y := 1 to Size do
      for X := 1 to Size do
        Place(Sub(Q, Y, X), D - 1, Y0 + (Y - 1) * Sub_, X0 + (X - 1) * Sub_,
          Sub_);
  end;
end;

(* Breadth-first search in BigBuf from cell index Start; resets only the
   cells reached by the previous search. *)
procedure BigBfs(Start: LongInt);
var
  Head, Tail, C, D: LongInt;

  procedure Visit(C2: LongInt);
  begin
    if (BigBuf[C2] = '.') and (BigDist[C2] < 0) then
    begin
      BigDist[C2] := D + 1;
      BigQ[Tail] := C2;
      Inc(Tail);
    end;
  end;

begin
  for Head := 0 to BigLast - 1 do BigDist[BigQ[Head]] := -1;

  BigDist[Start] := 0;
  BigQ[0] := Start;
  Head := 0;
  Tail := 1;

  while Head < Tail do
  begin
    C := BigQ[Head];
    D := BigDist[C];
    Inc(Head);
    if C >= BigN then Visit(C - BigN);
    if C < BigN * (BigN - 1) then Visit(C + BigN);
    if C mod BigN > 0 then Visit(C - 1);
    if C mod BigN < BigN - 1 then Visit(C + 1);
  end;

  BigLast := Tail;
end;

(* Summary for level L of room R, same format as LevelSummary. *)
procedure DeepSummary(R, L: Integer);
var
  Y, X, I, J, K, NumOpen, NumValues: LongInt;
  Connected, D, T, Cells: LongInt;
  Open: array of LongInt;
  Partners: array of LongInt;   { per opening: connected other openings }
  Hist: array[0..10] of LongInt;  { openings by partners, 10 = 10 or more }
  Value, Count: array[1..MaxValues] of LongInt;

  procedure AddIfOpen(Y, X: LongInt);
  begin
    if BigBuf[(Y - 1) * BigN + X - 1] = '.' then
    begin
      Open[NumOpen] := (Y - 1) * BigN + X - 1;
      Inc(NumOpen);
    end;
  end;

begin
  BigN := Size;
  for I := 1 to L do BigN := BigN * Size;
  Cells := BigN * BigN;
  if Length(BigBuf) <> Cells then
  begin
    SetLength(BigBuf, Cells);
    SetLength(BigDist, Cells);
    SetLength(BigQ, Cells);
  end;

  Place(R, L, 0, 0, BigN);
  for I := 0 to Cells - 1 do BigDist[I] := -1;
  BigLast := 0;

  SetLength(Open, 4 * BigN);
  NumOpen := 0;
  for X := 1 to BigN do AddIfOpen(1, X);
  for Y := 2 to BigN - 1 do AddIfOpen(Y, BigN);
  for X := 1 to BigN do AddIfOpen(BigN, X);
  for Y := 2 to BigN - 1 do AddIfOpen(Y, 1);

  SetLength(Partners, NumOpen);
  for I := 0 to NumOpen - 1 do Partners[I] := 0;

  Connected := 0;
  NumValues := 0;
  for I := 0 to NumOpen - 2 do
  begin
    BigBfs(Open[I]);
    for J := I + 1 to NumOpen - 1 do
    begin
      D := BigDist[Open[J]];
      if D >= 0 then
      begin
        Inc(Connected);
        Inc(Partners[I]);
        Inc(Partners[J]);
        K := 1;
        while (K <= NumValues) and (Value[K] <> D) do Inc(K);
        if K > NumValues then
        begin
          if NumValues >= MaxValues then Error('Too many cost values');
          Inc(NumValues);
          Value[K] := D;
          Count[K] := 0;
        end;
        Inc(Count[K]);
      end;
    end;
  end;

  for K := 0 to 10 do Hist[K] := 0;
  for I := 0 to NumOpen - 1 do
    if Partners[I] >= 10 then Inc(Hist[10]) else Inc(Hist[Partners[I]]);

  for I := 2 to NumValues do
  begin
    J := I;
    while (J > 1) and (Value[J - 1] > Value[J]) do
    begin
      T := Value[J]; Value[J] := Value[J - 1]; Value[J - 1] := T;
      T := Count[J]; Count[J] := Count[J - 1]; Count[J - 1] := T;
      Dec(J);
    end;
  end;

  Write('Room ', RoomName[R], ': ', NumOpen, ' openings, ',
    Int64(NumOpen) * (NumOpen - 1) div 2, ' pairs, ', Connected,
    ' connected; costs:');
  for K := 1 to NumValues do Write(' ', Value[K], 'x', Count[K]);
  WriteLn;
  Write('  openings with n partners (n:count, n > 0):');
  for K := 1 to 10 do
    if Hist[K] > 0 then Write(' ', K, ':', Hist[K]);
  WriteLn;
end;

(* ---- Edges level by level, bottom up -----------------------------------

   An edge connects two openings of a room on one level, with the cost in
   steps from opening cell to opening cell inside the room. Coordinates are
   0-based (Y, X) inside the room, as in day12xyz.txt. Level 0 = the mundane
   rooms (from Cost), level L = room R with its recursive form expanded
   L - 1 times, side Size^(L+1). The edges of level L are built only from
   the edges of level L - 1 of the sub-rooms. *)

const
  Inf = High(Int64);

type
  TPoint = record
    Y, X: Int64;
  end;
  TEdge = record
    A, B: TPoint;
    C: Int64;
  end;
  TEdgeList = array of TEdge;
  TArc = record
    To_: LongInt;
    C: Int64;
  end;

var
  Edges, NewEdges: array[1..MaxRooms] of TEdgeList;
  EdgeLevel: Integer;    { level Edges belongs to }

function PointLess(const P, Q: TPoint): Boolean;
begin
  PointLess := (P.Y < Q.Y) or ((P.Y = Q.Y) and (P.X < Q.X));
end;

function Pt(Y, X: Int64): TPoint;
begin
  Pt.Y := Y;
  Pt.X := X;
end;

procedure AddEdge(var List: TEdgeList; const A, B: TPoint; C: Int64);
var
  K: LongInt;
begin
  K := Length(List);
  SetLength(List, K + 1);
  List[K].A := A;
  List[K].B := B;
  List[K].C := C;
end;

(* Level 0: the six pairs of each mundane room, unconnected ones left out. *)
procedure InitEdges;
var
  R: Integer;
  M, L: Int64;
  N_, S_, W_, E_: TPoint;
begin
  M := Size div 2;
  L := Size - 1;
  N_ := Pt(0, M); S_ := Pt(L, M); W_ := Pt(M, 0); E_ := Pt(M, L);
  for R := 1 to NumRooms do
  begin
    SetLength(Edges[R], 0);
    if Cost[R, NS] >= 0 then AddEdge(Edges[R], N_, S_, Cost[R, NS]);
    if Cost[R, WE] >= 0 then AddEdge(Edges[R], W_, E_, Cost[R, WE]);
    if Cost[R, NW] >= 0 then AddEdge(Edges[R], N_, W_, Cost[R, NW]);
    if Cost[R, NE] >= 0 then AddEdge(Edges[R], N_, E_, Cost[R, NE]);
    if Cost[R, SW] >= 0 then AddEdge(Edges[R], S_, W_, Cost[R, SW]);
    if Cost[R, SE] >= 0 then AddEdge(Edges[R], S_, E_, Cost[R, SE]);
  end;
  EdgeLevel := 0;
end;

(* Edges of room R on level EdgeLevel + 1 into NewEdges[R]:
   1. Collect the edges of all sub-rooms (level EdgeLevel), shifted to the
      sub-room's position. Their end points are the nodes of a graph.
   2. Two nodes on orthogonally adjacent cells (always in two neighbouring
      sub-rooms) get an arc with cost 1, the step across the border.
   3. From each node on the outer border of R a depth-first search follows
      all arcs. Best[] holds the cheapest cost found so far per node; the
      search goes on from a node only if it reached it cheaper than before,
      so a better path found later replaces the cost.
   4. Every other border node reached gives a new edge with its Best. *)
procedure BuildRoom(R: Integer; Side, SubSide: Int64);
var
  Nodes: array of TPoint;
  NumNodes: LongInt;
  Arcs: array of array of TArc;
  Best: array of Int64;
  Border: array of LongInt;
  Y, X, Q: Integer;
  I, J, K, A, B: LongInt;
  E: TEdge;
  P, T: TPoint;

  procedure AddArc(From, To_: LongInt; C: Int64);
  var
    K: LongInt;
  begin
    K := Length(Arcs[From]);
    SetLength(Arcs[From], K + 1);
    Arcs[From][K].To_ := To_;
    Arcs[From][K].C := C;
  end;

  { Index of node P, -1 if there is none. Nodes is sorted. }
  function Find(const P: TPoint): LongInt;
  var
    Lo, Hi, Mid: LongInt;
  begin
    Find := -1;
    Lo := 0;
    Hi := NumNodes - 1;
    while Lo <= Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if PointLess(Nodes[Mid], P) then Lo := Mid + 1
      else if PointLess(P, Nodes[Mid]) then Hi := Mid - 1
      else
      begin
        Find := Mid;
        Exit;
      end;
    end;
  end;

  procedure Sort(Lo, Hi: LongInt);
  var
    I, J: LongInt;
    Pivot, T: TPoint;
  begin
    I := Lo;
    J := Hi;
    Pivot := Nodes[(Lo + Hi) div 2];
    repeat
      while PointLess(Nodes[I], Pivot) do Inc(I);
      while PointLess(Pivot, Nodes[J]) do Dec(J);
      if I <= J then
      begin
        T := Nodes[I]; Nodes[I] := Nodes[J]; Nodes[J] := T;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    if Lo < J then Sort(Lo, J);
    if I < Hi then Sort(I, Hi);
  end;

  procedure Dfs(V: LongInt; D: Int64);
  var
    K: LongInt;
    ND: Int64;
  begin
    for K := 0 to Length(Arcs[V]) - 1 do
    begin
      ND := D + Arcs[V][K].C;
      if ND < Best[Arcs[V][K].To_] then
      begin
        Best[Arcs[V][K].To_] := ND;
        Dfs(Arcs[V][K].To_, ND);
      end;
    end;
  end;

  function OnBorder(const P: TPoint): Boolean;
  begin
    OnBorder := (P.Y = 0) or (P.X = 0) or (P.Y = Side - 1) or (P.X = Side - 1);
  end;

begin
  { 1. all end points, sorted and without duplicates }
  SetLength(Nodes, 0);
  NumNodes := 0;
  for Y := 0 to Size - 1 do
    for X := 0 to Size - 1 do
    begin
      Q := Sub(R, Y + 1, X + 1);
      for K := 0 to Length(Edges[Q]) - 1 do
      begin
        SetLength(Nodes, NumNodes + 2);
        Nodes[NumNodes] := Pt(Y * SubSide + Edges[Q][K].A.Y,
                              X * SubSide + Edges[Q][K].A.X);
        Nodes[NumNodes + 1] := Pt(Y * SubSide + Edges[Q][K].B.Y,
                                  X * SubSide + Edges[Q][K].B.X);
        Inc(NumNodes, 2);
      end;
    end;

  SetLength(NewEdges[R], 0);
  if NumNodes = 0 then Exit;

  Sort(0, NumNodes - 1);
  J := 0;
  for I := 1 to NumNodes - 1 do
    if PointLess(Nodes[J], Nodes[I]) then
    begin
      Inc(J);
      Nodes[J] := Nodes[I];
    end;
  NumNodes := J + 1;
  SetLength(Nodes, NumNodes);

  SetLength(Arcs, NumNodes);
  for I := 0 to NumNodes - 1 do SetLength(Arcs[I], 0);

  { 1. edges of the sub-rooms, both directions }
  for Y := 0 to Size - 1 do
    for X := 0 to Size - 1 do
    begin
      Q := Sub(R, Y + 1, X + 1);
      for K := 0 to Length(Edges[Q]) - 1 do
      begin
        E := Edges[Q][K];
        A := Find(Pt(Y * SubSide + E.A.Y, X * SubSide + E.A.X));
        B := Find(Pt(Y * SubSide + E.B.Y, X * SubSide + E.B.X));
        AddArc(A, B, E.C);
        AddArc(B, A, E.C);
      end;
    end;

  { 2. steps across sub-room borders }
  for I := 0 to NumNodes - 1 do
  begin
    P := Nodes[I];
    J := Find(Pt(P.Y + 1, P.X));
    if J >= 0 then begin AddArc(I, J, 1); AddArc(J, I, 1); end;
    J := Find(Pt(P.Y, P.X + 1));
    if J >= 0 then begin AddArc(I, J, 1); AddArc(J, I, 1); end;
  end;

  { 3./4. search from each border node }
  SetLength(Border, 0);
  for I := 0 to NumNodes - 1 do
    if OnBorder(Nodes[I]) then
    begin
      SetLength(Border, Length(Border) + 1);
      Border[High(Border)] := I;
    end;

  SetLength(Best, NumNodes);
  for I := 0 to High(Border) - 1 do
  begin
    for J := 0 to NumNodes - 1 do Best[J] := Inf;
    Best[Border[I]] := 0;
    Dfs(Border[I], 0);
    for J := I + 1 to High(Border) do
      if Best[Border[J]] < Inf then
      begin
        P := Nodes[Border[I]];
        T := Nodes[Border[J]];
        AddEdge(NewEdges[R], P, T, Best[Border[J]]);
      end;
  end;
end;

(* Edges := edges of the next level for all rooms. *)
procedure NextLevel;
var
  R, I: Integer;
  Side, SubSide: Int64;
begin
  SubSide := Size;
  for I := 1 to EdgeLevel do SubSide := SubSide * Size;
  Side := SubSide * Size;
  for R := 1 to NumRooms do BuildRoom(R, Side, SubSide);
  for R := 1 to NumRooms do Edges[R] := NewEdges[R];
  Inc(EdgeLevel);
end;

(* Summary of Edges for room R, same format as DeepSummary (without the
   number of openings): connected pairs, costs, partners per opening. *)
procedure EdgeSummary(R: Integer);
var
  List: TEdgeList;
  Pts: array of TPoint;
  Partners: array of LongInt;
  Hist: array[0..10] of LongInt;
  Vals: array of Int64;
  I, J, K, N_: LongInt;
  T: Int64;

  function Index(const P: TPoint): LongInt;
  var
    I: LongInt;
  begin
    for I := 0 to High(Pts) do
      if (Pts[I].Y = P.Y) and (Pts[I].X = P.X) then Exit(I);
    SetLength(Pts, Length(Pts) + 1);
    Pts[High(Pts)] := P;
    SetLength(Partners, Length(Pts));
    Partners[High(Pts)] := 0;
    Index := High(Pts);
  end;

begin
  List := Edges[R];
  N_ := Length(List);
  SetLength(Pts, 0);
  SetLength(Partners, 0);
  SetLength(Vals, N_);
  for I := 0 to N_ - 1 do
  begin
    Vals[I] := List[I].C;
    { Index may enlarge Partners, so call it before indexing }
    K := Index(List[I].A);
    Inc(Partners[K]);
    K := Index(List[I].B);
    Inc(Partners[K]);
  end;

  for I := 1 to N_ - 1 do
  begin
    J := I;
    while (J > 0) and (Vals[J - 1] > Vals[J]) do
    begin
      T := Vals[J]; Vals[J] := Vals[J - 1]; Vals[J - 1] := T;
      Dec(J);
    end;
  end;

  Write('Room ', RoomName[R], ': ', N_, ' connected; costs:');
  I := 0;
  while I < N_ do
  begin
    J := I;
    while (J < N_) and (Vals[J] = Vals[I]) do Inc(J);
    Write(' ', Vals[I], 'x', J - I);
    I := J;
  end;
  WriteLn;

  for K := 0 to 10 do Hist[K] := 0;
  for I := 0 to High(Pts) do
    if Partners[I] >= 10 then Inc(Hist[10]) else Inc(Hist[Partners[I]]);
  Write('  openings with n partners (n:count, n > 0):');
  for K := 1 to 10 do
    if Hist[K] > 0 then Write(' ', K, ':', Hist[K]);
  WriteLn;
end;

var
  I, P, L, Code: Integer;
  K: LongInt;
  Side: Int64;

begin
  Load(ParamStr(1));
  WriteLn(NumRooms, ' rooms, size ', Size);

  { day12fpc <input> -e <level>: summary for one level from the edges }
  if (ParamStr(2) = '-e') and (ParamCount >= 3) then
  begin
    Val(ParamStr(3), L, Code);
    if (Code <> 0) or (L < 0) then Error('Level must be >= 0');
    InitEdges;
    while EdgeLevel < L do NextLevel;
    WriteLn('Level ', L, ' from edges, costs as value x count:');
    for I := 1 to NumRooms do EdgeSummary(I);

    { Edges of T with coordinates, 0-based (Y, X), side = Size^(L+1) }
    WriteLn;
    if RoomIndex['T'] = 0 then Error('No room T');
    Side := Size;
    for I := 1 to L do Side := Side * Size;
    WriteLn('Edges of T on level ', L, ' (0-based Y,X; side ', Side, '):');
    for K := 0 to Length(Edges[RoomIndex['T']]) - 1 do
      with Edges[RoomIndex['T']][K] do
        WriteLn('(', A.Y, ',', A.X, ')-(', B.Y, ',', B.X, '): ', C);
    Halt;
  end;

  { day12fpc <input> -s <level>: summary for one level, brute force }
  if (ParamStr(2) = '-s') and (ParamCount >= 3) then
  begin
    Val(ParamStr(3), L, Code);
    if (Code <> 0) or (L < 1) then Error('Level must be >= 1');
    WriteLn('Level ', L, ', costs as value x count:');
    for I := 1 to NumRooms do DeepSummary(I, L);
    Halt;
  end;

  { day12fpc <input> -s: summary only }
  if ParamStr(2) = '-s' then
  begin
    WriteLn('Mundane costs (', PairName[1], ' ', PairName[2], ' ', PairName[3],
      ' ', PairName[4], ' ', PairName[5], ' ', PairName[6], '):');
    for I := 1 to NumRooms do
    begin
      Write('Room ', RoomName[I], ':');
      for P := 1 to 6 do Write(' ', Cost[I, P]);
      WriteLn;
    end;
    WriteLn;
    WriteLn('Lowest recursive level, costs as value x count:');
    for I := 1 to NumRooms do LevelSummary(I);
    Halt;
  end;

  for I := 1 to NumRooms do Dump(I);
  if ParamCount >= 2 then WriteLevel(ParamStr(2));
  WriteLn;
  for I := 1 to NumRooms do LevelCosts(I);
end.
