program Day09p;

{ Day 9, part 2 with a plug DP (also "frontier DP" or "broken profile DP").

  The cells are processed row by row from top left to bottom right. The
  border between processed and still open cells (the "frontier") consists of
  W + 1 edge slots. Each slot has either no pipe sticking out (0) or the end
  of an open piece of path. Since paths cannot cross in the plane, the two
  ends of each piece form a pair of parentheses: 1 = "(" (left end),
  2 = ")" (right end).

  A state is the sequence of these marks. For each state we keep the number
  of layouts and the minimum and maximum cost.

  Slots before cell (I, J), J = 1 .. W:
    Slot J - 1 = edge into the cell from the left
    Slot J     = edge into the cell from above
  After the cell:
    Slot J - 1 = edge out of the cell at the bottom
    Slot J     = edge out of the cell to the right }

{$mode objfpc}

uses
  SysUtils;

const
  MaxSlots = 160;
  KeyWords = 5;   { 5 * 32 slots of 2 bits }

type
  TKey = record
    W: array[0..KeyWords - 1] of QWord;
  end;

  { Open hash table: state -> count, min. cost, max. cost }
  TTable = record
    Keys: array of TKey;
    Cnt: array of Double;
    MinC, MaxC: array of Int64;
    Hist: array of LongInt;    { Chain of the chosen pieces for the min. cost }
    Used: array of Boolean;
    Mask, Count: Integer;
  end;

var
  Board: array[0..141, 0..141] of Char;
  Size: Integer;

  Cur, Nxt: TTable;
  LastI, LastJ: Integer;

  { Result: closed loops }
  SolCount: Double;
  SolMin, SolMax: Int64;

  MaxStates: Integer;
  LogFile: Text;

  { Chosen pieces on free cells as a linked list: node N stands for piece
    HistTile[N] on the free cell, predecessor HistParent[N]. -1 is the
    empty list. Never cleaned up. }
  HistTile: array of Char;
  HistParent: array of LongInt;
  HistCount: LongInt;
  SolHist: LongInt;

{ ---- Reading and part 1 ---- }

procedure Load(FileName: String);
var
  T: Text;
  S: String;
begin
  Assign(T, FileName);
  Reset(T);
  while not Eof(T) do
  begin
    ReadLn(T, S);
    if Length(S) <> 0 then
    begin
      Inc(Size);
      Board[Size, 0] := '#';
      Move(S[1], Board[Size, 1], Length(S));
      Board[Size, Length(S) + 1] := '#';
    end;
  end;
  Inc(Size);
  Inc(Size);
  FillChar(Board[0], Size, '#');
  FillChar(Board[Size - 1], Size, '#');
  Close(T);
end;

function Fix: Boolean;
var
  I, J, K: Byte;
  C, D: Char;
  N, W, S, E: Boolean;
begin
  Fix := False;
  D := ' ';
  for I := 1 to Size - 2 do
    for J := 1 to Size - 2 do
    begin
      C := Board[I, J];
      if C = '.' then
      begin
        K := 0;
        N := Board[I - 1, J] in ['|', '7', 'F'];
        W := Board[I, J - 1] in ['-', 'L', 'F'];
        S := Board[I + 1, J] in ['|', 'J', 'L'];
        E := Board[I, J + 1] in ['-', 'J', '7'];
        if W and E then begin D := '-'; Inc(K); end;
        if N and S then begin D := '|'; Inc(K); end;
        if S and E then begin D := 'F'; Inc(K); end;
        if S and W then begin D := '7'; Inc(K); end;
        if N and E then begin D := 'L'; Inc(K); end;
        if N and W then begin D := 'J'; Inc(K); end;
        if K = 0 then
        begin
          N := Board[I - 1, J] in ['#', '-', 'J', 'L'];
          W := Board[I, J - 1] in ['#', '|', 'J', '7'];
          S := Board[I + 1, J] in ['#', '-', '7', 'F'];
          E := Board[I, J + 1] in ['#', '|', 'F', 'L'];
          if not W and not E then begin D := '-'; Inc(K); end;
          if not N and not S then begin D := '|'; Inc(K); end;
          if not S and not E then begin D := 'F'; Inc(K); end;
          if not S and not W then begin D := '7'; Inc(K); end;
          if not N and not E then begin D := 'L'; Inc(K); end;
          if not N and not W then begin D := 'J'; Inc(K); end;
        end;
        if K = 1 then
        begin
          Board[I, J] := D;
          Fix := True;
        end;
      end;
    end;
end;

function BaseCost(C: Char): Integer;
begin
  case C of
    '|': Result := 2;
    '-': Result := 3;
    'F': Result := 5;
    '7': Result := 7;
    'L': Result := 11;
    'J': Result := 13;
  else
    Result := 0;
  end;
end;

{ Cost of a piece }
function CellCost(C: Char; I, J: Integer): Int64;
begin
  Result := Int64(BaseCost(C)) * (I + 1000 * Int64(J - 1));
end;

{ ---- States ---- }

function GetSlot(const K: TKey; P: Integer): Integer; inline;
begin
  Result := (K.W[P shr 5] shr ((P and 31) * 2)) and 3;
end;

procedure SetSlot(var K: TKey; P, V: Integer); inline;
var
  Sh: Integer;
begin
  Sh := (P and 31) * 2;
  K.W[P shr 5] := (K.W[P shr 5] and not (QWord(3) shl Sh)) or (QWord(V) shl Sh);
end;

function HashKey(const K: TKey): QWord; inline;
var
  I: Integer;
begin
  Result := 1469598103934665603;
  for I := 0 to KeyWords - 1 do
  begin
    Result := (Result xor K.W[I]) * 1099511628211;
    Result := Result xor (Result shr 29);
  end;
end;

function SameKey(const A, B: TKey): Boolean; inline;
begin
  Result := (A.W[0] = B.W[0]) and (A.W[1] = B.W[1]) and (A.W[2] = B.W[2])
        and (A.W[3] = B.W[3]) and (A.W[4] = B.W[4]);
end;

procedure TabInit(var T: TTable; Cap: Integer);
var
  I: Integer;
begin
  SetLength(T.Keys, Cap);
  SetLength(T.Cnt, Cap);
  SetLength(T.MinC, Cap);
  SetLength(T.MaxC, Cap);
  SetLength(T.Hist, Cap);
  SetLength(T.Used, Cap);
  for I := 0 to Cap - 1 do T.Used[I] := False;
  T.Mask := Cap - 1;
  T.Count := 0;
end;

procedure TabClear(var T: TTable);
var
  I: Integer;
begin
  for I := 0 to T.Mask do T.Used[I] := False;
  T.Count := 0;
end;

procedure TabAdd(var T: TTable; const K: TKey; C: Double; MinV, MaxV: Int64;
  Hist: LongInt); forward;

procedure TabGrow(var T: TTable);
var
  Old: TTable;
  I: Integer;
begin
  Old := T;
  T.Keys := nil; T.Cnt := nil; T.MinC := nil; T.MaxC := nil; T.Hist := nil;
  T.Used := nil;
  TabInit(T, (Old.Mask + 1) * 2);
  for I := 0 to Old.Mask do
    if Old.Used[I] then
      TabAdd(T, Old.Keys[I], Old.Cnt[I], Old.MinC[I], Old.MaxC[I], Old.Hist[I]);
end;

{ Insert a state or merge it with an existing one }
procedure TabAdd(var T: TTable; const K: TKey; C: Double; MinV, MaxV: Int64;
  Hist: LongInt);
var
  H: Integer;
begin
  if (T.Count + 1) * 2 > T.Mask + 1 then TabGrow(T);

  H := Integer(HashKey(K) and QWord(T.Mask));
  while T.Used[H] do
  begin
    if SameKey(T.Keys[H], K) then
    begin
      T.Cnt[H] := T.Cnt[H] + C;
      if MinV < T.MinC[H] then
      begin
        T.MinC[H] := MinV;
        T.Hist[H] := Hist;
      end;
      if MaxV > T.MaxC[H] then T.MaxC[H] := MaxV;
      Exit;
    end;
    H := (H + 1) and T.Mask;
  end;

  T.Used[H] := True;
  T.Keys[H] := K;
  T.Cnt[H] := C;
  T.MinC[H] := MinV;
  T.MaxC[H] := MaxV;
  T.Hist[H] := Hist;
  Inc(T.Count);
end;

{ Find the partner of a parenthesis: to the right for "(" at P, to the
  left for ")" }
function Partner(const K: TKey; P: Integer): Integer;
var
  Depth, V, Step: Integer;
begin
  if GetSlot(K, P) = 1 then Step := 1 else Step := -1;
  Depth := 0;
  repeat
    V := GetSlot(K, P);
    if V = 1 then Inc(Depth, Step)
    else if V = 2 then Dec(Depth, Step);
    if Depth = 0 then Exit(P);
    Inc(P, Step);
  until False;
end;

function IsEmptyExcept(const K: TKey; A, B: Integer): Boolean;
var
  P: Integer;
begin
  for P := 0 to Size - 2 do
    if (P <> A) and (P <> B) and (GetSlot(K, P) <> 0) then Exit(False);
  Result := True;
end;

{ ---- Transitions ---- }

const
  Tiles: String = '|-7FJL';

{ Openings of a piece }
procedure Openings(C: Char; out N, S, W, E: Boolean);
begin
  N := C in ['|', 'L', 'J'];
  S := C in ['|', '7', 'F'];
  W := C in ['-', '7', 'J'];
  E := C in ['-', 'F', 'L'];
end;

{ Extend state K by cell (I, J) with piece C and add it to Nxt        }
function NewHist(C: Char; Parent: LongInt): LongInt;
begin
  if HistCount = Length(HistTile) then
  begin
    SetLength(HistTile, HistCount * 2);
    SetLength(HistParent, HistCount * 2);
  end;
  HistTile[HistCount] := C;
  HistParent[HistCount] := Parent;
  Result := HistCount;
  Inc(HistCount);
end;

{ Hist is the chain of state K. Free tells whether (I, J) is a free cell;
  only then the piece is appended to the chain. }
procedure Apply(const K: TKey; I, J: Integer; C: Char; Cnt: Double; MinV, MaxV: Int64;
  Hist: LongInt; Free: Boolean);
var
  N, S, W, E: Boolean;
  L, U, Down, Right: Integer;
  T: TKey;
  Add: Int64;
begin
  L := GetSlot(K, J - 1);
  U := GetSlot(K, J);

  if C = '#' then
  begin
    if (L <> 0) or (U <> 0) then Exit;
    TabAdd(Nxt, K, Cnt, MinV, MaxV, Hist);
    Exit;
  end;

  Openings(C, N, S, W, E);
  if N <> (U <> 0) then Exit;
  if W <> (L <> 0) then Exit;
  if E and (Board[I, J + 1] = '#') then Exit;
  if S and (Board[I + 1, J] = '#') then Exit;

  Add := CellCost(C, I, J);
  T := K;

  if N and W then
  begin
    { Two pieces of path meet }
    if (L = 1) and (U = 2) then
    begin
      { Closes a loop: only in the last cell and if nothing else is open
        any more }
      if (I = LastI) and (J = LastJ) and IsEmptyExcept(K, J - 1, J) then
      begin
        SolCount := SolCount + Cnt;
        if MinV + Add < SolMin then
        begin
          SolMin := MinV + Add;
          if Free then SolHist := NewHist(C, Hist) else SolHist := Hist;
        end;
        if MaxV + Add > SolMax then SolMax := MaxV + Add;
      end;
      Exit;
    end;

    if (L = 1) and (U = 1) then
      SetSlot(T, Partner(K, J), 1)        { ")" at U becomes "(" }
    else if (L = 2) and (U = 2) then
      SetSlot(T, Partner(K, J - 1), 2);   { "(" at L becomes ")" }
    { L = 2, U = 1: the two pieces are simply connected }

    Down := 0;
    Right := 0;
  end
  else if N or W then
  begin
    { One end comes in and continues at the bottom or to the right }
    if N then Down := U else Down := L;
    if S then Right := 0
    else
    begin
      Right := Down;
      Down := 0;
    end;
  end
  else
  begin
    { "F": a new piece of path begins }
    Down := 1;
    Right := 2;
  end;

  SetSlot(T, J - 1, Down);
  SetSlot(T, J, Right);
  if Free then Hist := NewHist(C, Hist);
  TabAdd(Nxt, T, Cnt, MinV + Add, MaxV + Add, Hist);
end;

{ After a row: shift all slots by one to the right, slot 0 empty            }
function ShiftRow(const K: TKey): TKey;
var
  P: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  for P := 1 to Size - 2 do
    SetSlot(Result, P, GetSlot(K, P - 1));
end;

procedure Swap;
var
  T: TTable;
begin
  T := Cur;
  Cur := Nxt;
  Nxt := T;
  TabClear(Nxt);
end;

procedure Run;
var
  I, J, H, K: Integer;
  Empty: TKey;
  C: Char;
  StartTime: QWord;
begin
  { Find the last cell with a pipe }
  for I := 1 to Size - 2 do
    for J := 1 to Size - 2 do
      if Board[I, J] <> '#' then
      begin
        LastI := I;
        LastJ := J;
      end;

  TabInit(Cur, 1024);
  TabInit(Nxt, 1024);
  FillChar(Empty, SizeOf(Empty), 0);
  SetLength(HistTile, 1 shl 20);
  SetLength(HistParent, 1 shl 20);
  HistCount := 0;
  SolHist := -1;
  TabAdd(Cur, Empty, 1, 0, 0, -1);

  SolCount := 0;
  SolMin := High(Int64);
  SolMax := Low(Int64);
  MaxStates := 0;
  StartTime := GetTickCount64;

  for I := 1 to Size - 2 do
  begin
    for J := 1 to Size - 2 do
    begin
      C := Board[I, J];
      for H := 0 to Cur.Mask do
        if Cur.Used[H] then
        begin
          if C = '.' then
          begin
            for K := 1 to 6 do
              Apply(Cur.Keys[H], I, J, Tiles[K], Cur.Cnt[H], Cur.MinC[H], Cur.MaxC[H],
                Cur.Hist[H], True);
          end
          else
            Apply(Cur.Keys[H], I, J, C, Cur.Cnt[H], Cur.MinC[H], Cur.MaxC[H],
              Cur.Hist[H], False);
        end;
      Swap;

      if Cur.Count > MaxStates then MaxStates := Cur.Count;
      WriteLn(LogFile, I, ' ', J, ' ', Cur.Count);
    end;

    { End of row: shift the slots }
    for H := 0 to Cur.Mask do
      if Cur.Used[H] then
        TabAdd(Nxt, ShiftRow(Cur.Keys[H]), Cur.Cnt[H], Cur.MinC[H], Cur.MaxC[H],
          Cur.Hist[H]);
    Swap;

    WriteLn('Row ', I:3, '  States ', Cur.Count:9, '  max ', MaxStates:9,
      '  ', (GetTickCount64 - StartTime) / 1000:0:1, ' s');
  end;
end;

{ Writes the board with the solution (minimum cost). The chain contains the
  pieces of the free cells in reverse order. The file contains the board
  first (without border), then below a mask of the same size with 'f' for
  the free cells. }
procedure WriteSolution(FileName: String);
var
  Free: array[0..141, 0..141] of Boolean;
  I, J: Integer;
  N: LongInt;
  T: Text;
begin
  for I := 0 to Size - 1 do
    for J := 0 to Size - 1 do
      Free[I, J] := Board[I, J] = '.';

  N := SolHist;
  for I := Size - 2 downto 1 do
    for J := Size - 2 downto 1 do
      if Free[I, J] then
      begin
        Board[I, J] := HistTile[N];
        N := HistParent[N];
      end;

  Assign(T, FileName);
  Rewrite(T);
  for I := 1 to Size - 2 do
  begin
    for J := 1 to Size - 2 do Write(T, Board[I, J]);
    WriteLn(T);
  end;
  for I := 1 to Size - 2 do
  begin
    for J := 1 to Size - 2 do
      if Free[I, J] then Write(T, 'f') else Write(T, '.');
    WriteLn(T);
  end;
  Close(T);

  WriteLn('Solution written to ', FileName);
end;

begin
  Load(ParamStr(1));
  while Fix do;

  Assign(LogFile, ChangeFileExt(ParamStr(1), '.dp'));
  Rewrite(LogFile);

  Run;

  Close(LogFile);
  WriteLn('Chain nodes: ', HistCount);

  WriteLn('Loops: ', SolCount:0:0);
  if SolCount > 0 then
  begin
    WriteLn('Cost min: ', SolMin);
    WriteLn('Cost max: ', SolMax);
    WriteSolution(ChangeFileExt(ParamStr(1), '.sol'));
  end;
end.
