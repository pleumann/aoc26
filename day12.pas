program Day12;

{ Z80 port of the -e approach in day12fpc.pas: edges per level, bottom up.
  The checking tools (brute force, -s) are only in day12fpc.pas.

  Call: day12 <input> <level>. Level 9 = the puzzle (8 expansions plus the
  mundane step). Output: per room the costs of its edges, then the edges
  of T with coordinates, same format as day12fpc -e.

  All arrays and numbers start at 0: rooms, cells, openings, edges, sides,
  grid rows and columns. That saves the "- 1" in every index. }

{$i bigint.pas}
{$ifdef SYS_ZXNEXT}
{$m 2048}            { 2K stack is plenty: no recursion; makes room for Layer 2 }
{$i layer2.pas}
{$i advent.pas}
{$endif}

const
  { day12.txt: 36 rooms of 19 x 19, day12a.txt: 4 rooms of 5 x 5 }
  MaxRooms = 40;
  MaxSize = 19;
  MaxCells = 361;    { MaxSize * MaxSize; pasta80 allows no expressions }

  { Openings and edges per room and level. Observed in day12.txt on
    levels 0..2: at most 4 connected openings and 6 edges per room. }
  MaxOpen = 4;
  MaxEdges = 6;      { all pairs of MaxOpen openings }
  { Openings of all sub-rooms of one room; day12.txt has at most 630 }
  MaxNodes = 640;
  { Openings and edges of all rooms on one level; day12.txt has 82 and 72
    on every level }
  MaxPoolO = 90;
  MaxPoolE = 80;
  MaxBorder = 76;    { 4 * MaxSize: openings on the outer border }
  MaxTemp = 20;      { new edges of one room before the limit check }

  NoRoom = 255;      { RoomIndex of a character that names no room }
  NoOpen = 255;      { BOpen of a border node that is no opening }

  { Sides of a room }
  SN = 0; SE = 1; SS = 2; SW = 3;

  { The six pairs of a mundane room: NS, WE, NW, NE, SW, SE }
  PairA: array[0..5] of Byte = (SN, SW, SN, SN, SS, SS);
  PairB: array[0..5] of Byte = (SS, SE, SW, SE, SW, SE);

  { SN <-> SS, SE <-> SW }
  OppSide: array[0..3] of Byte = (SS, SW, SN, SE);

type
  Grid = array[0..18, 0..18] of Char;        { [0..MaxSize - 1, ...] }
  Msg = String[40];

var
  InputName: String[20]; { read again for every level, see ReadRoom }
  { The only long string: locals are static in pasta80, so every String
    local would take 256 bytes for good. Used by Load, ReadRoom and the
    output, never at the same time. }
  Line: String;
  RoomName: array[0..39] of Char;            { room number -> name }
  RoomIndex: array[Char] of Byte;            { name -> room number }
  NumRooms, Size: Integer;

  Cost: array[0..5] of Integer;              { pairs of LV.Buf, -1 = none }

  { Edges of all rooms on two levels, [0..1] = old and new. An opening is
    a side (SN..SW) and a position along that side; an edge connects two
    openings of the same room (index into the room's openings) with its
    cost in steps. Openings and edges of all rooms of a level lie in one
    pool each, room R's from OFirst/EFirst on. }
  NumOpen, NumEdges: array[0..1, 0..39] of Byte;   { [Level, Room] }
  OFirst, EFirst: array[0..1, 0..39] of Byte;
  PoolO, PoolE: array[0..1] of Integer;      { used entries per level }
  OSideP: array[0..1, 0..89] of Byte;        { [Level, 0..MaxPoolO - 1] }
  OPosP: array[0..1, 0..89] of BigInt;
  EAP, EBP: array[0..1, 0..79] of Byte;      { [Level, 0..MaxPoolE - 1] }
  ECP: array[0..1, 0..79] of BigInt;
  Cur: Integer;          { index of the current level in the arrays above }
  Level: Integer;        { level the current arrays belong to }

  { The room being built. Its recursive form is not kept for all rooms
    but read again from the input for every level (ReadRoom): SubQ[K] =
    room number of sub-room K = Y * Size + X. }
  SubQ: array[0..360] of Byte;               { [0..MaxCells - 1] }

  { Search while building a room: one node per opening of each sub-room.
    The openings of sub-room K are the nodes NodeBase[K] ..
    NodeBase[K] + NumOpen - 1. }
  NumNodes: Integer;
  NodeBase: array[0..360] of Integer;
  Best: array[0..639] of BigInt;
  { Mark[V] = 2 * Stamp (+ 1 while V is in the queue) if Search number
    Stamp has reached V; any other value means not reached, Best[V] is
    then stale. So Search need not reset Best for all nodes. }
  Mark: array[0..639] of Byte;
  Stamp: Integer;                            { 1..127 }
  Queue: array[0..640] of Integer;           { ring buffer, MaxNodes + 1 }

  { Mundane room being loaded and Bfs on it. Only needed in Load, before
    Best is used, so it shares Best's memory. }
  LV: record
    Buf: Grid;
    Dist: array[0..18, 0..18] of Integer;
    QY, QX: array[0..360] of Byte;
  end absolute Best;

procedure Error(S: Msg);
begin
  WriteLn(S);
  Halt;
end;

(* X := I, for 0 <= I <= 32767. *)
procedure IntBig(I: Integer; var X: BigInt);
begin
  X := BigZero;
  X[0] := Lo(I);
  X[1] := Hi(I);
end;


(* ---- Room display on the Next ---------------------------------------- *)

{$ifdef SYS_ZXNEXT}
const
  Cell = 6;              { pixels per grid cell: 5 x 5 block plus 1 gap }
  GridTop = 16;          { pixel row of the grid, just below the title bar }
  { Wall colours (TextColor numbers), one per room in turn: the title
    stripes }
  WallColor: array[0..3] of Byte = (2, 6, 4, 5);

(* Shows row Y of the mundane grid of room R in the top right corner of
   Layer 2: walls as 5 x 5 blocks in the room's colour, the rest white, so
   the previous room disappears. *)
procedure ShowRow(R, Y: Integer; var S: String);
var
  X, I, XY, Color: Integer;
begin
  XY := (256 - Size * Cell) + (GridTop + Y * Cell) shl 8;   { x + 256 * y }
  for X := 1 to Size do
  begin
    if S[X] = '#' then Color := L2Normal[WallColor[R and 3]]
    else Color := L2Normal[7];
    for I := 0 to Cell - 2 do L2HLine(XY + I shl 8, Cell - 1, Color);
    XY := XY + Cell;
  end;
end;
{$else}
procedure ShowRow(R, Y: Integer; var S: String);
begin
end;
{$endif}

(* ---- Loading and the mundane rooms ------------------------------------ *)

(* Breadth-first search in Buf from (Y0, X0): Dist holds the number of
   steps to each cell, -1 for walls and unreachable cells. *)
procedure Bfs(Y0, X0: Integer);
var
  Head, Tail, Y, X, D: Integer;

  procedure Visit(Y, X: Integer);
  begin
    if (Y >= 0) and (Y < Size) and (X >= 0) and (X < Size) then
      if (LV.Buf[Y, X] = '.') and (LV.Dist[Y, X] < 0) then
      begin
        LV.Dist[Y, X] := D + 1;
        Inc(Tail);
        LV.QY[Tail] := Y;
        LV.QX[Tail] := X;
      end;
  end;

begin
  for Y := 0 to Size - 1 do
    for X := 0 to Size - 1 do
      LV.Dist[Y, X] := -1;

  LV.Dist[Y0, X0] := 0;
  LV.QY[0] := Y0;
  LV.QX[0] := X0;
  Head := 0;
  Tail := 0;

  while Head <= Tail do
  begin
    Y := LV.QY[Head];
    X := LV.QX[Head];
    D := LV.Dist[Y, X];
    Inc(Head);
    Visit(Y - 1, X);
    Visit(Y + 1, X);
    Visit(Y, X - 1);
    Visit(Y, X + 1);
  end;
end;

(* Index of the opening on side S (position Mid) of room R on level 0;
   added if it is not there yet. *)
function Opening0(R, S: Integer): Integer;
var
  J: Integer;
begin
  for J := 0 to NumOpen[0, R] - 1 do
    if OSideP[0, OFirst[0, R] + J] = S then
    begin
      Opening0 := J;
      Exit;
    end;
  if PoolO[0] >= MaxPoolO then Error('Too many openings');
  Inc(PoolO[0]);
  J := NumOpen[0, R];
  NumOpen[0, R] := J + 1;
  OSideP[0, OFirst[0, R] + J] := S;
  IntBig(Size div 2, OPosP[0, OFirst[0, R] + J]);
  Opening0 := J;
end;

(* Level-0 edges of room R from Buf. The openings are the middle cells of
   the walls (checked for day12.txt and day12a.txt). *)
procedure ComputeCosts(R: Integer);
var
  Mid, Last, P, E: Integer;
begin
  Mid := Size div 2;
  Last := Size - 1;

  Bfs(0, Mid);                           { from N }
  Cost[0] := LV.Dist[Last, Mid];         { NS }
  Cost[2] := LV.Dist[Mid, 0];            { NW }
  Cost[3] := LV.Dist[Mid, Last];         { NE }

  Bfs(Mid, 0);                           { from W }
  Cost[1] := LV.Dist[Mid, Last];         { WE }
  Cost[4] := LV.Dist[Last, Mid];         { SW }

  Bfs(Last, Mid);                        { from S }
  Cost[5] := LV.Dist[Mid, Last];         { SE }

  NumOpen[0, R] := 0;
  NumEdges[0, R] := 0;
  OFirst[0, R] := PoolO[0];
  EFirst[0, R] := PoolE[0];
  for P := 0 to 5 do
    if Cost[P] >= 0 then
    begin
      if PoolE[0] >= MaxPoolE then Error('Too many edges');
      Inc(PoolE[0]);
      E := EFirst[0, R] + NumEdges[0, R];
      Inc(NumEdges[0, R]);
      EAP[0, E] := Opening0(R, PairA[P]);
      EBP[0, E] := Opening0(R, PairB[P]);
      IntBig(Cost[P], ECP[0, E]);
    end;
end;

(* Reads all room definitions. Each one is a line 'Room "X":', then Size
   rows of the recursive grid, then Size rows of the mundane grid. Empty
   lines are ignored. Size is taken from the first grid row; all rooms
   must have the same size. Fills level 0. *)
procedure Load;
var
  T: Text;
  C: Char;
  R: Integer;          { current room, -1 = none yet }
  Row, X: Integer;     { grid rows read for the current room, 0..2 * Size }
begin
  for C := #0 to #255 do RoomIndex[C] := NoRoom;
  PoolO[0] := 0;
  PoolE[0] := 0;
  NumRooms := 0;
  R := -1;
  Size := 0;
  Row := 0;

{$ifdef SYS_ZXNEXT}
  OpenInput(T, InputName);
{$else}
  Assign(T, InputName);
  Reset(T);
{$endif}

  while not Eof(T) do
  begin
    ReadLn(T, Line);
    if Line <> '' then
    begin
      if Copy(Line, 1, 5) = 'Room ' then
      begin
        if (R >= 0) and (Row <> 2 * Size) then
          Error('Room ' + RoomName[R] + ' incomplete');
        if NumRooms >= MaxRooms then Error('Too many rooms');
        C := Line[7];
        if RoomIndex[C] <> NoRoom then Error('Room ' + C + ' defined twice');
        R := NumRooms;
        Inc(NumRooms);
        RoomName[R] := C;
        RoomIndex[C] := R;
        Row := 0;
      end
      else
      begin
        if R < 0 then Error('Grid before first room');
        if Size = 0 then
        begin
          Size := Length(Line);
          if Size > MaxSize then Error('Rooms too large');
          if not Odd(Size) then Error('Room size must be odd');
        end;
        if Length(Line) <> Size then Error('Wrong row length: ' + Line);
        if Row >= 2 * Size then
          Error('Room ' + RoomName[R] + ' has too many rows');

        if Row >= Size then
        begin
          for X := 0 to Size - 1 do LV.Buf[Row - Size, X] := Line[X + 1];
          ShowRow(R, Row - Size, Line);
        end;
        Inc(Row);

        if Row = 2 * Size then ComputeCosts(R);
      end;
    end;
  end;

  Close(T);

  if (R >= 0) and (Row <> 2 * Size) then
    Error('Room ' + RoomName[R] + ' incomplete');

  Cur := 0;
  Level := 0;

  for Row := 0 to MaxNodes - 1 do Mark[Row] := 0;
  Stamp := 0;
end;

(* Reads the next room definition from T into SubQ: the recursive form as
   room numbers, the mundane form only goes to the screen (ShowRow). The
   rooms come in the same order as in Load, so this must be room R. *)
procedure ReadRoom(var T: Text; R: Integer);
var
  Row, X, Q: Integer;
begin
  Line := '';
  while not Eof(T) and (Copy(Line, 1, 5) <> 'Room ') do ReadLn(T, Line);
  if (Copy(Line, 1, 5) <> 'Room ') or (Line[7] <> RoomName[R]) then
    Error('Room ' + RoomName[R] + ' not found');

  Row := 0;
  while Row < 2 * Size do
  begin
    if Eof(T) then Error('Room ' + RoomName[R] + ' incomplete');
    ReadLn(T, Line);
    if Line <> '' then
    begin
      if Row < Size then
        for X := 0 to Size - 1 do
        begin
          Q := RoomIndex[Line[X + 1]];
          if Q = NoRoom then
            Error('Room ' + RoomName[R] + ' uses unknown room ' + Line[X + 1]);
          SubQ[Row * Size + X] := Q;
        end
      else
        ShowRow(R, Row - Size, Line);
      Inc(Row);
    end;
  end;
end;

(* ---- Next level ------------------------------------------------------- *)

var
  { Border nodes of the room being built: node id, side and position on
    the side of the new room }
  NumBorder: Integer;
  BNode: array[0..75] of Integer;            { K * 4 + J, as in Queue }
  BSide: array[0..75] of Byte;               { [0..MaxBorder - 1] }
  BPos: array[0..75] of BigInt;
  { New edges of the room being built, between border nodes }
  NumTemp: Integer;
  TA, TB: array[0..19] of Byte;              { [0..MaxTemp - 1] }
  TC: array[0..19] of BigInt;
  { Opening index on the new level per border node, NoOpen = not used }
  BOpen: array[0..75] of Byte;

(* Cheapest costs from node Start (K * 4 + J: opening J of sub-room K) to
   all nodes of the room in SubQ, from the level-Cur edges of its
   sub-rooms. A worklist instead of the recursive search in day12fpc: a
   node goes back into the list whenever it is reached cheaper than
   before, so the result is the same. The queue holds K * 4 + J
   (MaxOpen = 4), so the sub-room comes back with shr/and; Best and Mark
   use the compact NodeBase[K] + J. *)
procedure Search(Start: Integer);
var
  Head, Tail, C, V, K, J, J2, K2, Q, Q2, E, EF, OF2, W, S, S2, Last: Integer;
  D, ND: BigInt;

  procedure Relax(K, J: Integer);
  var
    W: Integer;
    M: Byte;
  begin
    W := NodeBase[K] + J;
    M := Mark[W];
    if M shr 1 <> Stamp then
    begin
      { first time in this search }
      Best[W] := ND;
      Mark[W] := 2 * Stamp + 1;
      Queue[Tail] := K * 4 + J;
      if Tail = MaxNodes then Tail := 0 else Inc(Tail);
    end
    else if BigCmp(ND, Best[W]) < 0 then
    begin
      Best[W] := ND;
      if M and 1 = 0 then
      begin
        Mark[W] := M + 1;
        Queue[Tail] := K * 4 + J;
        if Tail = MaxNodes then Tail := 0 else Inc(Tail);
      end;
    end;
  end;

begin
  Inc(Stamp);
  if Stamp > 127 then
  begin
    for V := 0 to MaxNodes - 1 do Mark[V] := 0;
    Stamp := 1;
  end;

  V := NodeBase[Start shr 2] + Start and 3;
  Best[V] := BigZero;
  Mark[V] := 2 * Stamp + 1;
  Queue[0] := Start;
  Head := 0;
  Tail := 1;
  Last := Size * Size - Size;    { sub-rooms K >= Last are in the bottom row }

  while Head <> Tail do
  begin
    C := Queue[Head];
    if Head = MaxNodes then Head := 0 else Inc(Head);
    K := C shr 2;
    J := C and 3;
    V := NodeBase[K] + J;
    Mark[V] := 2 * Stamp;
    Q := SubQ[K];
    D := Best[V];

    { Edges inside the sub-room }
    EF := EFirst[Cur, Q];
    for E := EF to EF + NumEdges[Cur, Q] - 1 do
    begin
      W := -1;
      if EAP[Cur, E] = J then W := EBP[Cur, E]
      else if EBP[Cur, E] = J then W := EAP[Cur, E];
      if W >= 0 then
      begin
        ND := D;
        BigAdd(ND, ECP[Cur, E]);
        Relax(K, W);
      end;
    end;

    { Step across the border into the neighbouring sub-room }
    OF2 := OFirst[Cur, Q] + J;
    S := OSideP[Cur, OF2];
    K2 := -1;
    case S of
      SN: if K >= Size then K2 := K - Size;
      SS: if K < Last then K2 := K + Size;
      SW: if K mod Size <> 0 then K2 := K - 1;
      SE: if (K + 1) mod Size <> 0 then K2 := K + 1;
    end;
    if K2 >= 0 then
    begin
      Q2 := SubQ[K2];
      S2 := OppSide[S];
      E := OFirst[Cur, Q2];
      for J2 := 0 to NumOpen[Cur, Q2] - 1 do
      begin
        if OSideP[Cur, E] = S2 then
          if BigCmp(OPosP[Cur, E], OPosP[Cur, OF2]) = 0 then
          begin
            ND := D;
            BigAdd(ND, BigOne);
            Relax(K2, J2);
          end;
        Inc(E);
      end;
    end;
  end;
end;

(* Edges of room R (recursive form in SubQ) on level Level + 1 into index
   1 - Cur. SubSide = side of the sub-rooms (Size^(Level+1)). *)
procedure BuildRoom(R: Integer; var SubSide: BigInt);
var
  Y, X, Q, J, S, I, I2, N, E, K, V, Last: Integer;
  P: BigInt;
  OnBorder: Boolean;
begin
  { Node numbers }
  NumNodes := 0;
  for K := 0 to Size * Size - 1 do
  begin
    NodeBase[K] := NumNodes;
    NumNodes := NumNodes + NumOpen[Cur, SubQ[K]];
    if NumNodes > MaxNodes then Error('Too many nodes');
  end;

  { Openings of the sub-rooms that lie on the outer border }
  NumBorder := 0;
  Last := Size - 1;
  for Y := 0 to Last do
    for X := 0 to Last do
      if (Y = 0) or (Y = Last) or (X = 0) or (X = Last) then
      begin
        K := Y * Size + X;
        Q := SubQ[K];
        for J := 0 to NumOpen[Cur, Q] - 1 do
        begin
          S := OSideP[Cur, OFirst[Cur, Q] + J];
          OnBorder := False;
          if ((S = SN) and (Y = 0)) or ((S = SS) and (Y = Last)) then
          begin
            OnBorder := True;
            IntBig(X, P);
          end;
          if ((S = SW) and (X = 0)) or ((S = SE) and (X = Last)) then
          begin
            OnBorder := True;
            IntBig(Y, P);
          end;
          if OnBorder then
          begin
            if NumBorder >= MaxBorder then Error('Too many border nodes');
            BNode[NumBorder] := K * 4 + J;
            BSide[NumBorder] := S;
            BigMul(P, SubSide);
            BigAdd(P, OPosP[Cur, OFirst[Cur, Q] + J]);
            BPos[NumBorder] := P;
            Inc(NumBorder);
          end;
        end;
      end;

  { Cheapest path between each pair of border nodes }
  NumTemp := 0;
  for I := 0 to NumBorder - 2 do
  begin
    Search(BNode[I]);
    for I2 := I + 1 to NumBorder - 1 do
    begin
      V := NodeBase[BNode[I2] shr 2] + BNode[I2] and 3;
      if Mark[V] shr 1 = Stamp then
      begin
        if NumTemp >= MaxTemp then Error('Too many edges');
        TA[NumTemp] := I;
        TB[NumTemp] := I2;
        TC[NumTemp] := Best[V];
        Inc(NumTemp);
      end;
    end;
  end;

  { Only border nodes with an edge become openings of the new level }
  N := 1 - Cur;
  for I := 0 to NumBorder - 1 do BOpen[I] := NoOpen;
  NumOpen[N, R] := 0;
  OFirst[N, R] := PoolO[N];
  EFirst[N, R] := PoolE[N];
  for E := 0 to NumTemp - 1 do
    for I2 := 1 to 2 do
    begin
      if I2 = 1 then I := TA[E] else I := TB[E];
      if BOpen[I] = NoOpen then
      begin
        J := NumOpen[N, R];
        if J >= MaxOpen then
          Error('Room ' + RoomName[R] + ': too many openings');
        if PoolO[N] >= MaxPoolO then Error('Too many openings');
        Inc(PoolO[N]);
        NumOpen[N, R] := J + 1;
        OSideP[N, OFirst[N, R] + J] := BSide[I];
        OPosP[N, OFirst[N, R] + J] := BPos[I];
        BOpen[I] := J;
      end;
    end;

  if NumTemp > MaxEdges then
    Error('Room ' + RoomName[R] + ': too many edges');
  if PoolE[N] + NumTemp > MaxPoolE then Error('Too many edges');
  PoolE[N] := PoolE[N] + NumTemp;
  NumEdges[N, R] := NumTemp;
  for E := 0 to NumTemp - 1 do
  begin
    EAP[N, EFirst[N, R] + E] := BOpen[TA[E]];
    EBP[N, EFirst[N, R] + E] := BOpen[TB[E]];
    ECP[N, EFirst[N, R] + E] := TC[E];
  end;
end;

{$ifdef SYS_ZXNEXT}
const
  LevelRow = 5;      { level n is shown in row LevelRow + n }
  ResultRow = 19;    { result text from here, below the room grid }

var
  StartTime: Real;   { Frames at program start, 50 per second }

(* Seconds since StartTime, one decimal. *)
function Elapsed: Msg;
begin
  Str((Frames - StartTime) / 50 :0:1, Line);
  Elapsed := Line;
end;

{$endif}

(* All rooms one level up, reading the input once more for their
   recursive forms. *)
procedure NextLevel;
var
  R, I: Integer;
  SubSide, B: BigInt;
  T: Text;
begin
  IntBig(Size, B);
  SubSide := B;
  for I := 1 to Level do BigMul(SubSide, B);

  PoolO[1 - Cur] := 0;
  PoolE[1 - Cur] := 0;
{$ifdef SYS_ZXNEXT}
  { One row per level, edges so far updated in place: no scrolling, and
    only the number is rewritten when it changes (less flicker). Columns
    1..17 only, the room grid is on the right (ShowRow). }
  GotoXY(1, LevelRow + Level + 1);
  Write('Level ', Level + 1, ':', 0:3, ' edges');
  I := 0;
{$else}
  Write('Level ', Level + 1, ' ');
{$endif}

  Assign(T, InputName);
  Reset(T);
  for R := 0 to NumRooms - 1 do
  begin
    ReadRoom(T, R);
    BuildRoom(R, SubSide);
{$ifdef SYS_ZXNEXT}
    if PoolE[1 - Cur] <> I then
    begin
      I := PoolE[1 - Cur];
      GotoXY(9, LevelRow + Level + 1);
      Write(I:3);
    end;
{$else}
    Write('.');
{$endif}
  end;
  Close(T);

  Cur := 1 - Cur;
{$ifndef SYS_ZXNEXT}
  WriteLn(' ', PoolE[Cur], ' edges');
{$endif}
  Inc(Level);
end;

(* ---- Output ----------------------------------------------------------- *)

(* Costs of the edges of room R, sorted, as value x count. *)
{$ifndef SYS_ZXNEXT}
procedure Summary(R: Integer);
var
  V: array[0..5] of BigInt;                  { [0..MaxEdges - 1] }
  T: BigInt;
  N, I, J: Integer;
begin
  N := NumEdges[Cur, R];
  for I := 0 to N - 1 do V[I] := ECP[Cur, EFirst[Cur, R] + I];
  for I := 1 to N - 1 do
  begin
    J := I;
    while (J > 0) and (BigCmp(V[J - 1], V[J]) > 0) do
    begin
      T := V[J]; V[J] := V[J - 1]; V[J - 1] := T;
      J := J - 1;
    end;
  end;

  Write('Room ', RoomName[R], ': ', N, ' connected; costs:');
  I := 0;
  while I < N do
  begin
    J := I;
    while (J < N) and (BigCmp(V[J], V[I]) = 0) do J := J + 1;
    BigStr(V[I], Line);
    Write(' ', Line, 'x', J - I);
    I := J;
  end;
  WriteLn;
end;
{$endif}

(* Coordinates (Y, X) of opening J of room R; Last = side - 1. *)
procedure Coords(R, J: Integer; var Last, Y, X: BigInt);
var
  O: Integer;
begin
  O := OFirst[Cur, R] + J;
  case OSideP[Cur, O] of
    SN: begin Y := BigZero; X := OPosP[Cur, O]; end;
    SS: begin Y := Last; X := OPosP[Cur, O]; end;
    SW: begin Y := OPosP[Cur, O]; X := BigZero; end;
    SE: begin Y := OPosP[Cur, O]; X := Last; end;
  end;
end;

{$ifdef SYS_ZXNEXT}
type
  Num = String[20];

(* Character width W in pixels for all following text (8 = 32 columns,
   5 = 51 columns). The control code also moves the cursor down a row, so
   go to the top first. *)
procedure CharWidth(W: Integer);
begin
  GotoXY(1, 1);
  Write(#30, Chr(W));
end;

(* Draws one edge in 5 pixel characters (51 columns): the two points as
   column vectors (Y over X) in drawn brackets, left and right, a line
   between them and the cost above the line. Text row Row holds the cost,
   rows Row + 1 and Row + 2 the vectors. *)
procedure DrawEdge(Row: Integer; var Y1, X1, Y2, X2, Cost: BigInt);
var
  SY1, SX1, SY2, SX2, SC: Num;
  W, Top, LeftCol, RightCol, XL, XR: Integer;

  procedure ToNum(var X: BigInt; var S: Num);
  begin
    BigStr(X, Line);
    S := Line;
    if Length(S) > W then W := Length(S);
  end;

  (* A over B, right-aligned in W columns from column Col, in brackets. *)
  procedure Vector(Col: Integer; var A, B: Num);
  var
    BL, BR: Integer;     { x of the left and right bracket }
  begin
    GotoXY(Col, Row + 1);
    Write(A:W);
    GotoXY(Col, Row + 2);
    Write(B:W);
    BL := (Col - 1) * 5 - 3;
    BR := (Col - 1 + W) * 5 + 1;
    Plot(BL + 2, Top); Draw(-2, 0); Draw(0, 15); Draw(2, 0);
    Plot(BR - 2, Top); Draw(2, 0); Draw(0, 15); Draw(-2, 0);
  end;

begin
  W := 0;
  ToNum(Y1, SY1); ToNum(X1, SX1); ToNum(Y2, SY2); ToNum(X2, SX2);
  BigStr(Cost, Line);
  SC := Line;

  Top := Row * 8;                  { pixel row of text row Row + 1 }
  LeftCol := 2;
  RightCol := 50 - W;              { right bracket near the right edge }
  Vector(LeftCol, SY1, SX1);
  Vector(RightCol, SY2, SX2);

  { The edge between the brackets, at the middle of the vectors }
  XL := (LeftCol - 1 + W) * 5 + 8;
  XR := (RightCol - 1) * 5 - 10;
  Plot(XL, Top + 7);
  Draw(XR - XL, 0);

  { The cost centered above it }
  GotoXY((XL + XR) div 10 + 1 - Length(SC) div 2, Row);
  Write(SC);
end;
{$endif}

(* Edges of room R with coordinates, the smaller point (Y, then X) first,
   as day12fpc does it. *)
procedure ShowEdges(R: Integer);
var
  Side, Last, Y1, X1, Y2, X2, T, B: BigInt;
  E, I, C: Integer;

  procedure W(var X: BigInt);
  begin
    BigStr(X, Line);
    Write(Line);
  end;

begin
  IntBig(Size, B);
  Side := B;
  for I := 1 to Level do BigMul(Side, B);
  Last := Side;
  BigSub(Last, BigOne);

{$ifdef SYS_ZXNEXT}
  GotoXY(1, ResultRow);
  Write('Part 1 is the cost of this edge');
  GotoXY(1, ResultRow + 1);
  Write('in room ', RoomName[R], ' on level ', Level, ':');
  CharWidth(5);      { the edges need 51 columns }
{$else}
  Write('Edges of ', RoomName[R], ' on level ', Level, ' (0-based Y,X; side ');
  W(Side);
  WriteLn('):');
{$endif}

  for E := 0 to NumEdges[Cur, R] - 1 do
  begin
    Coords(R, EAP[Cur, EFirst[Cur, R] + E], Last, Y1, X1);
    Coords(R, EBP[Cur, EFirst[Cur, R] + E], Last, Y2, X2);
    C := BigCmp(Y2, Y1);
    if (C < 0) or ((C = 0) and (BigCmp(X2, X1) < 0)) then
    begin
      T := Y1; Y1 := Y2; Y2 := T;
      T := X1; X1 := X2; X2 := T;
    end;
{$ifdef SYS_ZXNEXT}
    { 4 rows per edge; there is room for one (T has one) }
    DrawEdge(ResultRow + 3 + 4 * E, Y1, X1, Y2, X2, ECP[Cur, EFirst[Cur, R] + E]);
{$else}
    Write('('); W(Y1); Write(','); W(X1); Write(')-(');
    W(Y2); Write(','); W(X2); Write('): ');
    W(ECP[Cur, EFirst[Cur, R] + E]);
    WriteLn;
{$endif}
  end;
{$ifdef SYS_ZXNEXT}
  CharWidth(8);      { back to 32 columns for the title bar }
{$endif}
end;

var
  I, L, Code: Integer;

begin
{$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.12');
  StartTime := Frames;

  { No parameters on the Next: the puzzle input and level }
  InputName := '../day12.txt';
  L := 9;
  Load;
  GotoXY(1, 3);
  Write('Rooms: ', NumRooms);
  GotoXY(1, 4);
  Write('Width: ', Size);
{$else}
  InputName := ParamStr(1);
  Load;
  WriteLn(NumRooms, ' rooms, size ', Size);

  Val(ParamStr(2), L, Code);
  if (Code <> 0) or (L < 0) then Error('Level must be >= 0');
{$endif}

  while Level < L do NextLevel;
{$ifdef SYS_ZXNEXT}
  GotoXY(1, LevelRow + L + 2);
  Write('Done.');
{$endif}

{$ifndef SYS_ZXNEXT}
  WriteLn('Level ', L, ' from edges, costs as value x count:');
  for I := 0 to NumRooms - 1 do Summary(I);
  WriteLn;
{$endif}
  if RoomIndex['T'] = NoRoom then Error('No room T');
  ShowEdges(RoomIndex['T']);
{$ifdef SYS_ZXNEXT}
  Title('AoC 2026.12 [' + Elapsed + 's]');
  ReadKey;
{$endif}
end.
