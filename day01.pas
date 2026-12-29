program Day01;

{$i layer2.pas}
{$i advent.pas}

var
  T: Text;

  A: array[0..999] of Byte;
  S: String;
  I: Integer;

  Part1, Part2: Real;
  Time: Real;

function Score: Real;
var
  I, X, Y, Z: Integer;
begin
  X := 0;
  Y := 0;
  Z := 0;

  for I := 0 to 999 do
  begin
    if A[I] > A[Z] then
    begin
      Z := I;

      if A[Z] > A[Y] then
      begin
        Z := Y; Y := I;

        if A[Y] > A[X] then
        begin
          Y := X; X := I;
        end;
      end;
    end;
  end;

  Score := 1.0 * X * Y * Z;
end;

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.01');
  Time := Frames;

  for I := 1 to 9 do
  begin
    GotoXY(1, 1 + 2 * I);
    Write(I * 100, (I * 100) + 99:29);
  end;

  OpenInput(T, '../day01.txt');

  while not Eof(T) do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      Val(S, I);
      Inc(A[I]);
      Plot(28 + 2 * (I mod 100), 16 * (I div 100) + 7 - A[I]);
    end;
  end;

  Close(T);

  Part1 := Score;

  for I := 0 to 999 do
    if A[I] <> 0 then
      A[I] := 1000 - A[I];

  Part2 := Score;

  GotoXY(8, 21);
  Write('Part 1:', Part1:9:0);
  GotoXY(8, 22);
  Write('Part 2:', Part2:9:0);

  Time := (Frames - Time) / 50;
  Str(Time:0:2, S);
  Title('AoC 2026.01 [' + S + 's]');

  ReadKey;
end.
