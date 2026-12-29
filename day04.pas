program Day04;

{$m 2048}
{$i layer2.pas}
{$i advent.pas}

var
  T: Text;
  S: String;
  I, Num, Part1, Part2, J, X, Y, Cols, X0: Integer;
  Time: Real;

  Pattern: array[0..1599] of Char;
  Buffer: array[0..20479] of Char;     (* day04.txt: 20000 characters *)
  Count: Integer;

procedure Paint(X, Y: Integer; C: Char);
begin
  case C of
    'r': TextColor(Red);
    'o': TextColor(Cyan);
    'y': TextColor(Yellow);
    'g': TextColor(Green);
    'b': TextColor(Blue);
    'v': TextColor(Magenta);
    '?': TextColor(Black);
  end;
  BrightOn;
  Plot(X, Y);
  TextColor(Black);
  BrightOff;
end;

function CanSolve(S: String; L: Byte): Boolean;
var
  I, J: Byte;
begin
  //WriteLn('Tyring L=', L);

  I := 1;
  for J := L + 1 to Length(S) do
  begin
    // WriteLn(S, I:4, J:4);
    if S[I] = '?' then
    begin
      S[I] := S[J];
    end
    else if (S[J] <> '?') and (S[J] <> S[I]) then
      Exit(False);

    Inc(I);
    if I > L then I := 1;
  end;

  CanSolve := True;
end;

function CanSolve2(L: Integer): Boolean;
var
  I, J: Integer;
begin
  //WriteLn('Tyring L=', L);

  I := 0;
  for J := 0 to Count - 1 do
  begin
    // WriteLn(S, I:4, J:4);
    if Pattern[I] = '?' then
    begin
      Pattern[I] := Buffer[J];
      //Paint(I - 1, Buffer[J]);
    end
    else if (Buffer[J] <> '?') and (Buffer[J] <> Pattern[I]) then
      Exit(False);

    Inc(I);
    if I = L then I := 0;
  end;

  CanSolve2 := True;
end;

function Solve(Num: Integer; S: String): Byte;
var
  I, J, X, Y: Byte;
begin
  for I := 1 to Length(S) do
    if CanSolve(S, I) then
    begin
      X := Lo(Num);
      Y := 16 + Hi(Num) * 9;

      for J := 1 to I do
        Paint(X, Y + J - 1, S[J]);

      Exit(I);
    end;
end;

begin
  SetCpuSpeed(3);
  L2Init;
  Title('AoC 2026.04');

  Time := Frames;

  OpenInput(T, '../day04.txt');

  GotoXY(4, 24);
  Write('Part 1: ');

  Num := 0;
  while not Eof(T) do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      Move(S[1], Buffer[Count], Length(S));
      Inc(Count, Length(S));
      Inc(Part1, Solve(Num, S));
      Inc(Num);

      if CounterDue then ShowCounter(12, 24, 4, Part1);
    end;
  end;

  ShowCounter(12, 24, 4, Part1);

  Close(T);

  Cols := SizeOf(Pattern) div 8;          // 197
  X0   := 128 - (Cols + 1) div 2; // linke Datenspalte
  Rect(X0 - 2, 166, X0 + Cols + 1, 177, False);

  // Rect(28, 166, 28 + 199, 166 + 11, False);

  GotoXY(18, 24);
  Write('Part 2: ');

  for I := 1 to SizeOf(Pattern) do
  begin
    if CounterDue then ShowCounter(26, 24, 0, I);

    FillChar(Pattern, I, '?');
    if (CanSolve2(I)) then
    begin
      ShowCounter(26, 24, 0, I);

      X := X0;

      // X := 30;
      Y := 0;

      for J := 0 to I - 1 do
      begin
        Paint(X, 168 + Y, Pattern[J]);
        Inc(Y);
        if Y = 8 then
        begin
          Y := 0;
          Inc(X);
        end;
      end;

      Part2 := I;
      Break;
    end;
  end;

  Time := (Frames - Time) / 50;
  Str(Time:0:2, S);

  Title('AoC 2026.04 [' + S + 's]');

  ReadKey;
end.
