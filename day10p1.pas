program Day10P1;

{ Part 1. Part 2 is a program of its own (day10p2.pas), because it needs
  almost all of the memory. }

{$m 2048}

{$i layer2.pas}
{$i advent.pas}

const
  MaxRows = 50;      { day10.txt: at most 49 rows }
  MaxCols = 100;     { day10.txt: at most 97 columns }

  StartChar = '@';   { Character of a start position on the board }
  TargetChar = 'S';  { Character of a target on the board }

  WallColor = 5;     { Colors of the drawing }
  FloodColor = 6;
  StartColor = 4;
  TargetColor = 2;

  MapTop = 88;       { Drawing area below the table: }
  MapHeight = 104;   { pixel rows 88 to 191 }

var
  T: Text;                                   { file being read }
  Board: array[1..MaxRows, 1..MaxCols] of Char;
  Round: array[1..MaxRows, 1..MaxCols] of Integer;   { Distance to the
                                               nearest '@', 9999 = none yet }
  Rows, Cols: Integer;                       { Size of the current board }
  GridNum: Integer;                          { Number of the board in the file }

  MapX, MapY: Integer;                       { top left corner of the drawing }
  Scale: Integer;                            { Pixels per cell }

  Product: Real;      { Product of the sums of all boards in the file }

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
    if Rows = MaxRows then
    begin
      WriteLn('Too many rows');
      Halt;
    end;
    if Length(S) > MaxCols then
    begin
      WriteLn('Too many columns');
      Halt;
    end;

    if Cols = 0 then
      Cols := Length(S)
    else if Length(S) <> Cols then
    begin
      WriteLn('Row ', Rows + 1, ' has ', Length(S), ' columns, not ', Cols);
      Halt;
    end;

    Inc(Rows);
    Move(S[1], Board[Rows, 1], Cols);

    if Eof(T) then
      S := ''
    else
      ReadLn(T, S);
  end;

  ReadGrid := Rows > 0;
end;

{ Sets Round to 0 for each start position ('@') and to 9999 ("infinite")
  for all other cells. Returns the number of start positions. }
function FindStarts: Integer;
var
  I, J, K: Integer;
begin
  K := 0;
  for I := 1 to Rows do
    for J := 1 to Cols do
      if Board[I, J] = StartChar then
      begin
        Round[I, J] := 0;
        Inc(K);
      end
      else
        Round[I, J] := 9999;

  FindStarts := K;
end;

{ Paints cell (I, J) in the current color. }
procedure DrawCell(I, J: Integer);
var
  X, Y: Integer;
begin
  X := MapX + (J - 1) * Scale;
  Y := MapY + (I - 1) * Scale;
  Rect(X, Y, X + Scale - 1, Y + Scale - 1, True);
end;

{ Paints all cells with the character C in the color Color. }
procedure DrawCells(C: Char; Color: Integer);
var
  I, J: Integer;
begin
  TextColor(Color);
  for I := 1 to Rows do
    for J := 1 to Cols do
      if Board[I, J] = C then DrawCell(I, J);
end;

{ Clears the drawing area and paints the maze as large as possible.        }
procedure DrawMap;
begin
  TextColor(7);
  Rect(0, MapTop, 255, 191, True);

  Scale := 256 div Cols;
  if MapHeight div Rows < Scale then Scale := MapHeight div Rows;
  MapX := (256 - Cols * Scale) div 2;
  MapY := MapTop + (MapHeight - Rows * Scale) div 2;

  DrawCells('#', WallColor);
  DrawCells(StartChar, StartColor);
  DrawCells(TargetChar, TargetColor);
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
  improved in this pass take effect immediately. Cells that are reached for
  the first time get painted.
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
      if (Dst = 9999) and (Board[I, J] <> TargetChar) then DrawCell(I, J);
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

{ Called once for each board. }
procedure Process;
var
  Starts, Total, Passes: Integer;
begin
  Starts := FindStarts;
  GotoXY(1, 5 + GridNum);
  Write(GridNum:3, ' ', Cols, 'x', Rows);
  GotoXY(11, 5 + GridNum);
  Write(Starts:6);

  DrawMap;
  TextColor(FloodColor);
  Passes := 1;
  while DoRound do
  begin
    Inc(Passes);
    if CounterDue then
    begin
      TextColor(0);
      ShowCounter(24, 5 + GridNum, 6, Passes);
      TextColor(FloodColor);
    end;
  end;
  TextColor(0);
  ShowCounter(24, 5 + GridNum, 6, Passes);

  Total := Sum;
  GotoXY(18, 5 + GridNum);
  Write(Total:5);

  Product := Product * Total;
end;

{ Reads all boards from FileName and calls Process for each one. }
procedure ProcessFile(FileName: String);
begin
  OpenInput(T, FileName);

  GridNum := 0;
  Product := 1;
  while ReadGrid do
  begin
    Inc(GridNum);
    Process;
  end;

  Close(T);
end;

var
  Time: Real;
  S: String[12];

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.10');

  Time := Frames;

  GotoXY(1, 3); Write('Part 1: n/a');
  GotoXY(1, 5); Write('Map Size  Robots   Sum Passes');

  ProcessFile('../day10.txt');

  GotoXY(9, 3); Write(Product:0:0);

  Str((Frames - Time) / 50:0:1, S);
  Title('AoC 2026.10 [' + S + 's]');

  ReadKey;
end.
