program Day07;

{$m 2048}

{$ifdef SYS_ZXNEXT}
{$i layer2.pas}
{$i advent.pas}
{$i nextpi.pas}
{$endif}

{ ---------------------------------------------------------------------- }
{ Hashtable name -> ID, open addressing with linear probing. IDs are     }
{ numbered 0, 1, 2, ... in the order they are added. The names are kept }
{ back to back in Pool; name Id is Pool[StrStart[Id]..StrStart[Id+1]-1]. }
{ A slot only holds the ID (-1 = empty).                                 }
{ day07.txt has 874 distinct IDs with 3576 letters; 1499 slots (prime)  }
{ keep the load at ~58%.                                                 }
{ ---------------------------------------------------------------------- }

const
  HashSize = 1499;
  HashMax  = 1498;   { HashSize - 1 (no const expressions in pasta80) }
  MaxIds   = 899;    { highest ID number }
  MaxStart = 900;    { MaxIds + 1 }
  PoolMax  = 3999;   { highest index in Pool }
  MaxLocs  = 789;
  ArgAt      = -1;   { Arg3 of an at rule }
  ArgBetween = -2;   { Arg3 of a between rule }    { highest index in Locations (778 rules) }

{$ifdef SYS_ZXNEXT}
  InputFile = '../day07.txt';
  SystemFile = 'day07.sys';   { on the Pi, where .pisend puts files, too }
  Solver = 'python3 day07.py day07.sys day07.res';
{$else}
  InputFile = 'day07.txt';
  SystemFile = 'day07.sys';
{$endif}

type
  HashKey = String[6];   { longest ID in day07.txt has 6 letters }

  Operator = (opAt, opFrom, opBetween);

  { One entry per input line. Id is the subject's number from IdOf.      }
  { The kind of rule is encoded in Arg3 (see KindOf):                    }
  {   at:      Arg1 = X,  Arg2 = Y,  Arg3 = ArgAt                          }
  {   from:    Arg1 = DX, Arg2 = DY, Arg3 = Id of the reference (>= 0)     }
  {   between: Arg1, Arg2 = Ids of the two references, Arg3 = ArgBetween  }
  LocationData = record
    Id: Integer;
    Arg1, Arg2, Arg3: Integer;
  end;

var
  Slots: array[0..HashMax] of Integer;        { ID, -1 = empty }
  Pool: array[0..PoolMax] of Char;             { all names back to back }
  StrStart: array[0..MaxStart] of Integer;     { start of each name in Pool }
  HashCount: Integer;                          { IDs added so far }
  Locations: array[0..MaxLocs] of LocationData;
  NumLocations: Integer;   { entries used in Locations }
  NumIds: Integer;         { distinct IDs, numbered 0..NumIds-1 }
  LocOf: array[0..MaxIds] of Integer;   { first rule of an ID, -1 if none }
  Resolved: Boolean;       { cleared by Calculate if an ID has no rule }

{ Kind of rule N, decoded from Arg3. }
function KindOf(N: Integer): Operator;
begin
  if Locations[N].Arg3 >= 0 then
    KindOf := opFrom
  else if Locations[N].Arg3 = ArgAt then
    KindOf := opAt
  else
    KindOf := opBetween;
end;

procedure HashClear;
var
  I: Integer;
begin
  for I := 0 to HashMax do
    Slots[I] := -1;
  HashCount := 0;
  StrStart[0] := 0;
end;

{ Kept below HashSize at every step, so no 16-bit overflow: }
{ HashMax * 13 + 255 < 32767.                               }
function HashOf(var Key: HashKey): Integer;
var
  I, H: Integer;
begin
  H := 0;
  for I := 1 to Length(Key) do
    H := (H * 13 + Ord(Key[I])) mod HashSize;
  HashOf := H;
end;

{ True if Key is the name of ID Id. }
function HashEquals(var Key: HashKey; Id: Integer): Boolean;
var
  I, P: Integer;
  Same: Boolean;
begin
  P := StrStart[Id];
  Same := StrStart[Id + 1] - P = Length(Key);
  I := 1;
  while Same and (I <= Length(Key)) do
  begin
    Same := Pool[P] = Key[I];
    P := P + 1;
    I := I + 1;
  end;
  HashEquals := Same;
end;

{ Slot holding Key, or the empty slot where it would go. }
function HashSlot(var Key: HashKey): Integer;
var
  H: Integer;
  Found: Boolean;
begin
  H := HashOf(Key);
  Found := False;
  while (Slots[H] >= 0) and not Found do
    if HashEquals(Key, Slots[H]) then
      Found := True
    else
      H := (H + 1) mod HashSize;
  HashSlot := H;
end;

{ Returns True and the ID if Key exists, False otherwise. }
function HashGet(var Key: HashKey; var Id: Integer): Boolean;
var
  H: Integer;
begin
  H := HashSlot(Key);
  Id := Slots[H];
  HashGet := Id >= 0;
end;

{ Adds Key (which must not exist yet) and returns its new ID. }
function HashAdd(var Key: HashKey): Integer;
var
  H, I, P: Integer;
begin
  if HashCount > MaxIds then
  begin
    WriteLn('Too many IDs');
    Halt;
  end;
  P := StrStart[HashCount];
  if P + Length(Key) > PoolMax + 1 then
  begin
    WriteLn('Name pool full');
    Halt;
  end;

  for I := 1 to Length(Key) do
  begin
    Pool[P] := Key[I];
    P := P + 1;
  end;
  StrStart[HashCount + 1] := P;

  H := HashSlot(Key);
  Slots[H] := HashCount;
  HashAdd := HashCount;
  HashCount := HashCount + 1;
end;

{ Name of ID Id. }
function NameOf(Id: Integer): HashKey;
var
  I: Integer;
  K: HashKey;
begin
  K := '';
  for I := StrStart[Id] to StrStart[Id + 1] - 1 do
    K := K + Pool[I];
  NameOf := K;
end;

{ Number of an ID; a new ID gets the next free number. }
function IdOf(var Key: HashKey): Integer;
var
  V: Integer;
begin
  if not HashGet(Key, V) then
  begin
    V := HashAdd(Key);
    LocOf[V] := -1;
    NumIds := NumIds + 1;
  end;
  IdOf := V;
end;

procedure Load(FileName: String);
var
  T: Text;
  S: String[40];
  L, P: Byte;
  N: Integer;
  W: HashKey;

  { Reads up to the next space and moves P behind it. }
  function NextWord: HashKey;
  var
    R: HashKey;
  begin
    R := '';
    while (P <= L) and (S[P] <> ' ') do
    begin
      R := R + S[P];
      Inc(P);
    end;
    Inc(P);
    NextWord := R;
  end;

  { Reads a signed number and moves P behind the following ',' or ' '. }
  function NextNumber: Integer;
  var
    R: Integer;
    Neg: Boolean;
  begin
    Neg := False;
    if S[P] = '+' then
      Inc(P)
    else if S[P] = '-' then
    begin
      Neg := True;
      Inc(P);
    end;
    R := 0;
    while (P <= L) and (S[P] >= '0') and (S[P] <= '9') do
    begin
      R := R * 10 + Ord(S[P]) - 48;
      Inc(P);
    end;
    Inc(P);
    if Neg then R := -R;
    NextNumber := R;
  end;

  function NextId: Integer;
  var
    K: HashKey;
  begin
    K := NextWord;
    NextId := IdOf(K);
  end;

begin
  HashClear;
  NumIds := 0;
  NumLocations := 0;

  GotoXY(5, 6); Write('locations.');

{$ifdef SYS_ZXNEXT}
  OpenInput(T, FileName);
{$else}
  Assign(T, FileName);
  Reset(T);
{$endif}

  while not Eof(T) do
  begin
    ReadLn(T, S);
    L := Length(S);
    if L > 0 then
    begin
      if NumLocations > MaxLocs then
      begin
        WriteLn('Too many locations');
        Halt;
      end;
      N := NumLocations;
      P := 1;

      Locations[N].Id := NextId;
      if LocOf[Locations[N].Id] < 0 then
        LocOf[Locations[N].Id] := N;
      W := NextWord;                              { 'is' }

      if (S[P] = '+') or (S[P] = '-') then
      begin                                       { DX,DY from REF }
        Locations[N].Arg1 := NextNumber;
        Locations[N].Arg2 := NextNumber;
        W := NextWord;                            { 'from' }
        Locations[N].Arg3 := NextId;
      end
      else
      begin
        W := NextWord;
        if W = 'at' then
        begin                                     { at X,Y }
          Locations[N].Arg1 := NextNumber;
          Locations[N].Arg2 := NextNumber;
          Locations[N].Arg3 := ArgAt;
        end
        else
        begin                                     { between A and B }
          Locations[N].Arg1 := NextId;
          W := NextWord;                          { 'and' }
          Locations[N].Arg2 := NextId;
          Locations[N].Arg3 := ArgBetween;
        end;
      end;

      NumLocations := NumLocations + 1;
{$ifdef SYS_ZXNEXT}
      if CounterDue then ShowCounter(1, 6, 3, NumLocations);
{$endif}
    end;
  end;

  Close(T);

  GotoXY(1, 6); Write(NumLocations:3, ' locations.');
end;

{ ---------------------------------------------------------------------- }
{ Tree of a calculation, drawn on Layer 2 while it is being calculated.  }
{ The root is on the left, each level one XStep further right. Leaves    }
{ (at rules) get the next free row, inner nodes sit at the mean of their }
{ children, so the tree grows from the leaves towards the root. Each    }
{ level has its own color.                                               }
{ ---------------------------------------------------------------------- }

var
  TreeDraw: Boolean;           { draw while calculating }
  TreeLeaves, TreeDepth: Integer;
  TreeX0, TreeY0, XStep, YStep, NextLeafY: Integer;

{ Counts leaves and depth of the tree below rule Loc (for the layout). }
{$a-}
procedure Measure(Loc, Depth: Integer);
var
  R: Integer;
begin
  if Depth > TreeDepth then TreeDepth := Depth;
  case KindOf(Loc) of
    opAt:
      TreeLeaves := TreeLeaves + 1;
    opFrom:
      begin
        R := LocOf[Locations[Loc].Arg3];
        if R >= 0 then Measure(R, Depth + 1);
      end;
    opBetween:
      begin
        R := LocOf[Locations[Loc].Arg1];
        if R >= 0 then Measure(R, Depth + 1);
        R := LocOf[Locations[Loc].Arg2];
        if R >= 0 then Measure(R, Depth + 1);
      end;
  end;
end;
{$a+}

{$ifdef SYS_ZXNEXT}
const
  { Sinclair stripes, one color per level (drawn bright) }
  LevelColor: array[0..3] of Byte = (2, 6, 4, 5);  { red, yellow, green, cyan }

{ Draws node Loc at depth Depth and row SY, with black lines to its      }
{ children at rows SY1 (from, between) and SY2 (between). The node gets  }
{ the color of its level. Name and position (X, Y) of the node are shown }
{ at text position 1,3.                                                  }
procedure DrawNode(Loc, Depth, SY, SY1, SY2, X, Y: Integer);
var
  SX: Integer;
begin
  SX := TreeX0 + Depth * XStep;

  TextColor(0);
  if KindOf(Loc) <> opAt then
  begin
    Plot(SX, SY);
    Draw(XStep - 2, SY1 - SY);      { stop short of the child's square }
  end;
  if KindOf(Loc) = opBetween then
  begin
    Plot(SX, SY);
    Draw(XStep - 2, SY2 - SY);
  end;

  BrightOn;
  TextColor(LevelColor[Depth mod 4]);
  Rect(SX - 1, SY - 1, SX + 1, SY + 1, True);
  BrightOff;

  { Fixed field widths, so a shorter text overwrites a longer one }
  TextColor(0);
  GotoXY(1, 8);
  Write(NameOf(Locations[Loc].Id), '=', X:5, ',', Y:5);

  Delay(20);
end;
{$endif}

{ Position given by rule Loc. References use the first rule of the      }
{ referenced ID. If an ID has no rule, Resolved becomes False and X, Y  }
{ are meaningless, so set Resolved := True before calling.              }
{ Depth is the level in the tree (0 for the root), SY returns the row   }
{ the node was drawn at (only meaningful if TreeDraw is set).           }
{$a-}
procedure Calculate(Loc, Depth: Integer; var X, Y, SY: Integer);
var
  R1, R2, X2, Y2, SY1, SY2: Integer;
begin
  X := 0;
  Y := 0;
  SY := 0;
  SY1 := 0;
  SY2 := 0;

  case KindOf(Loc) of
    opAt:
      begin
        X := Locations[Loc].Arg1;
        Y := Locations[Loc].Arg2;
        SY := NextLeafY;
        NextLeafY := NextLeafY + YStep;
      end;

    opFrom:
      begin
        R1 := LocOf[Locations[Loc].Arg3];
        if R1 < 0 then
          Resolved := False
        else
        begin
          Calculate(R1, Depth + 1, X, Y, SY1);
          X := X + Locations[Loc].Arg1;
          Y := Y + Locations[Loc].Arg2;
          SY := SY1;
        end;
      end;

    opBetween:
      begin
        R1 := LocOf[Locations[Loc].Arg1];
        R2 := LocOf[Locations[Loc].Arg2];
        if (R1 < 0) or (R2 < 0) then
          Resolved := False
        else
        begin
          Calculate(R1, Depth + 1, X, Y, SY1);
          Calculate(R2, Depth + 1, X2, Y2, SY2);
          { Not (X + X2) div 2: the sum can exceed 32767. }
          X := X + (X2 - X) div 2;
          Y := Y + (Y2 - Y) div 2;
          SY := SY1 + (SY2 - SY1) div 2;
        end;
      end;
  end;

{$ifdef SYS_ZXNEXT}
  if Resolved and TreeDraw then
    DrawNode(Loc, Depth, SY, SY1, SY2, X, Y);
{$endif}
end;
{$a+}

{ ---------------------------------------------------------------------- }
{ Writes the rules as a linear system for day07.py.   One unknown per ID  }
{ (its number from IdOf), one equation per rule, solved separately for   }
{ X and Y with the same coefficients:                                    }
{   at:      A          = x          | y                                 }
{   from:    A - B      = dx         | dy                                }
{   between: 2A - B - C = 0          | 0                                 }
{ File format (all integers, separated by blanks):                       }
{   line 1:    NumIds NumEquations TargetId    (TargetId -1 if unknown)  }
{   then each: K  Col1 Coef1 .. ColK CoefK  Bx By                        }
{ ---------------------------------------------------------------------- }
var
  Line: String;

{ Appends a number and a space to Line. }
procedure Add(Value: Integer);
var
  Digits: String[6];
begin
  Str(Value, Digits);
  Line := Line + Digits + ' ';
end;

{ On the Next, FileName is on the Pi and gets written by one echo command }
{ per line. Check PiError afterwards.                                     }
procedure WriteSystem(FileName: String; var Target: HashKey);
var
{$ifndef SYS_ZXNEXT}
  T: Text;
{$endif}
  N, TargetId: Integer;

  procedure StartLine;
  begin
{$ifdef SYS_ZXNEXT}
    Line := 'echo ';
{$else}
    Line := '';
{$endif}
  end;

  procedure EndLine;
  begin
{$ifdef SYS_ZXNEXT}
    Line := Line + '>> ';
    Line := Line + FileName;
    PiExec(Line);
{$else}
    WriteLn(T, Line);
{$endif}
  end;

begin
  if not HashGet(Target, TargetId) then
    TargetId := -1;

{$ifdef SYS_ZXNEXT}
  Line := 'rm -f ';
  Line := Line + FileName;
  PiExec(Line);
{$else}
  Assign(T, FileName);
  Rewrite(T);
{$endif}

  StartLine;
  Add(NumIds); Add(NumLocations); Add(TargetId);
  EndLine;

  for N := 0 to NumLocations - 1 do
  begin
    StartLine;
    case KindOf(N) of
      opAt:
        begin
          Add(1);
          Add(Locations[N].Id); Add(1);
        end;
      opFrom:
        begin
          Add(2);
          Add(Locations[N].Id); Add(1);
          Add(Locations[N].Arg3); Add(-1);
        end;
      opBetween:
        begin
          Add(3);
          Add(Locations[N].Id); Add(2);
          Add(Locations[N].Arg1); Add(-1);
          Add(Locations[N].Arg2); Add(-1);
        end;
    end;

    if KindOf(N) = opBetween then
    begin
      Add(0); Add(0);
    end
    else
    begin
      Add(Locations[N].Arg1); Add(Locations[N].Arg2);
    end;
    EndLine;

{$ifdef SYS_ZXNEXT}
    if CounterDue then ShowCounter(1, 11, 3, N + 1);
{$endif}
  end;

{$ifdef SYS_ZXNEXT}
  ShowCounter(1, 11, 3, NumLocations);
{$else}
  Close(T);
{$endif}
end;

var
  S: HashKey;
  X, Y, Id, Loc, SY: Integer;
{$ifdef SYS_ZXNEXT}
  T: String[12];
{$endif}
  R: Real;

begin
{$ifdef SYS_ZXNEXT}
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.07');

  R := Frames;
{$endif}

  GotoXY(1, 3); Write('Part 1: n/a');
  GotoXY(1, 4); Write('Part 2: n/a');

  Load(InputFile);

  // GotoXY(1, 7); Write('Evaluate SHOVEL...');

  S := 'SHOVEL';
  Resolved := HashGet(S, Id);       { name -> ID }
  if Resolved then
    Resolved := LocOf[Id] >= 0;     { ID -> its first rule }

  if Resolved then
  begin
    Loc := LocOf[Id];
    TreeDraw := False;
{$ifdef SYS_ZXNEXT}
    { Layout: fit the tree into the screen below the title }
    TreeLeaves := 0;
    TreeDepth := 0;
    Measure(Loc, 0);
    TreeY0 := 20;
    XStep := 16;
    if TreeDepth > 0 then
      if (247 div TreeDepth) < XStep then XStep := 247 div TreeDepth;
    TreeX0 := 252 - TreeDepth * XStep;   { deepest level at the right edge }
    YStep := 16;
    if (168 div TreeLeaves) < YStep then YStep := 168 div TreeLeaves;
    NextLeafY := TreeY0 + YStep div 2;
    TreeDraw := True;
{$endif}
    Calculate(Loc, 0, X, Y, SY);
  end;

  GotoXY(9, 3); Write(X, ',', Y);

{$ifdef SYS_ZXNEXT}
  GotoXY(1, 10); Write('Find Pi...');

  if PiInit then
  begin
    GotoXY(1, 10); Write('Send matrix...');
    GotoXY(5, 11); Write('equations.');

    S := 'X';
    PiFlash := True;
    WriteSystem(SystemFile, S);
    GotoXY(1, 12); Write('Call solver...');
    PiExec(Solver);
    if PiReadLn(Line) then
    begin
      GotoXY(9, 4); Write(Line);
    end;
    PiFlash := False;
    Border(7);
  end;

  GotoXY(1, 14);
  if PiError then
    Write('No answer from Pi.')
  else
    Write('Done.');

  Str((Frames - R) / 50 :0:1, T);
  Title('AoC 2026.07 [' + T + 's]');

  ReadKey;
{$else}
  WriteLn(NumLocations, ' locations, ', NumIds, ' IDs');
  if Resolved then
    WriteLn('Part 1: ', X, ',', Y)
  else
    WriteLn('Part 1: SHOVEL cannot be resolved');
  S := 'X';
  WriteSystem(SystemFile, S);
  WriteLn('Equations written to ', SystemFile);
{$endif}
end.
