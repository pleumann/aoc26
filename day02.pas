program Day02;

{$i layer2.pas}
{$i advent.pas}

const
  Paper: array[0..5] of Byte = (
    Red, Cyan, Yellow, Green, Blue, Magenta
  );

  Ink: array[0..5] of Byte = (
    White, Black, Black, Black, White, White
  );

var
  T: Text;

  A: array[0..999] of Byte;
  S: String;
  I, J, D, Pos, Dist, Idx: Integer;
  C: Char;

  Part1, Part2: Real;
  Time: Real;

  Stock: array[0..5] of Integer;

procedure ShowStock(I: Integer);
begin
  GotoXY(5 + 4 * I, 4);
  if I >= 3 then Write(' ');
  TextBackground(Paper[I]);
  TextColor(Ink[I]);
  BrightOn;
  Write(Stock[I]:3);
  TextBackground(White);
  TextColor(Black);
  BrightOff;
end;

procedure Box(Offset, Index, Color: Integer);
var
  X, Y: Integer;
begin
  X := 32 (*+ Offset*) + (Index mod 48) * 4;
  Y := 56 + (Index div 48) * 4;
  TextColor(Paper[Color]);
  BrightOn;
  Rect(X, Y, X + 2, Y + 2, True);
  TextColor(Black);
  BrightOff;
end;

function Index(C: Char): Integer;
begin
  case C of
    'r': Exit(0);
    'o': Exit(1);
    'y': Exit(2);
    'g': Exit(3);
    'b': Exit(4);
    'v': Exit(5);
  else
    Exit(-1);
  end;
end;

function Next(var I: Integer): Integer;
begin
  for J := 6 downto 1 do
  begin
    if Stock[I] > 0 then
    begin
      Dec(Stock[I]);
      ShowStock(I);
      Exit(J);
    end;

    Dec(I);
    if I < 0 then I := 5;
  end;

  Exit(-1);
end;

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.02');
  Time := Frames;

  GotoXY(2, 3);
  for I := 0 to 5 do
    ShowStock(I);

  Rect(30, 54, 224, 148, False);
  //Rect(142, 44, 142 + 98, 44 + 104, False);

  OpenInput(T, '../day02.txt');

  Pos := 0;
  Dist := 0;

  Idx := 0;
  Box(0, 0, 0);

  GotoXY(3, 22);
  Write('Part 1: ');

  while not Eof(T) do
  begin
    Read(T, C);
    // Write(C);

    J := Index(C);
    if J = -1 then Break;

    Inc(Stock[J]);
    ShowStock(J);

    if J <= Pos then Inc(J, 6);

    Inc(Dist, J - Pos);
    Pos := J mod 6;

    Inc(Idx);
    Box(0, Idx, Pos);

    if CounterDue then ShowCounter(11, 22, 0, Dist);
  end;

  ShowCounter(11, 22, 0, Dist);

  Pos := 0;
  Dist := 0;

  Idx := 0;

  Box(128, 0, 0);

  GotoXY(19, 22);
  Write('Part 2: ');

  D := Next(Pos);
  while D <> -1 do
  begin
    Inc(Dist, D);

    Inc(Idx);
    Box(128, Idx, Pos);

    if CounterDue then ShowCounter(27, 22, 0, Dist);

    D := Next(Pos);
  end;

  ShowCounter(27, 22, 0, Dist);

  Time := (Frames - Time) / 50;
  Str(Time:0:2, S);
  Title('AoC 2026.02 [' + S + 's]');

  ReadKey;
end.
