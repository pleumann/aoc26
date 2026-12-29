program Day03;

{$m 2048}

{$i layer2.pas}
{$i advent.pas}

type
  PPoint = ^TPoint;
  TPoint = record
    X, Y: Byte;
    Next: PPoint;
  end;

var
  Data: array[0..140, 0..140] of Boolean;
  List: PPoint;
  Part1, Part2: Integer;
  Time: Real;
  S: String;

procedure Load(FileName: String);
var
  T: Text;
  S: String;
  I, J, X, Y: Byte;
  This, Last: PPoint;
begin
  OpenInput(T, FileName);
  I := 0;
  while not Eof(T) do
  begin
    ReadLn(T, S);
    for J := 1 to Length(S) do
      if S[J] = '#' then
      begin
        Data[I, J - 1] := True;
        New(This);
        with This^ do
        begin
          X := I;
          Y := J - 1;
          Next := nil;
        end;
        if List = nil then
        begin
          List := This;
          Last := List;
        end
        else
        begin
          Last^.Next := This;
          Last := This;
        end;
      end;
    Inc(I);
  end;

  Close(T);
end;

procedure Pixels;
var
  P: PPoint;
begin
  P := List;
  while P <> nil do
  begin
    Plot(58 + P^.Y, 26+P^.X);
    P := P^.Next;
  end;
end;

procedure ShowParts;
begin
  ShowCounter(11, 24, 4, Part1);
  ShowCounter(27, 24, 4, Part2);
end;

function Solve(Part: Byte): Integer;
var
  I, J, K, L, V, H, X, Y: Byte;
  P, Q: PPoint;
begin
  P := List;
  while P <> nil do
  begin
    I := P^.X;
    J := P^.Y;
    Q := P^.Next;
    while Q <> nil do
    begin
      K := Q^.X;
      V := K - I;

      if not ((Part = 1) xor (V = 0)) then
      begin
        if V > J then Break;    // West point valid?

        L := Q^.Y;

        if L > J then
        begin
          H := L - J;
          if H <= 140 - K then  // South point valid?
            if Data[I + H, J - V] then
              if Data[K + H, L - V] then
              begin
                if Part = 1 then Inc(Part1);
                Inc(Part2);

                if CounterDue then ShowParts;

                TextColor(Part2 and 7);
                BrightOn;
                Plot(58 + J, 26 + I);
                Draw(H, V);
                Draw(-V, H);
                Draw(-H, -V);
                Draw(V, -H);
                TextColor(Black);
                BrightOff;
              end;
        end;
      end;

      Q := Q^.Next;
    end;

    P := P^.Next;
  end;

  ShowParts;
end;

begin
  SetCpuSpeed(3);
  L2Init;

  Title('AoC 2026.03');
  Time := Frames;
  Rect(56, 24, 56 + 144, 24 + 144, False);
  GotoXY(3, 24);
  Write('Part 1:    0    Part 2:    0');

  Load('../day03.txt');

  Pixels;
  Solve(1);

  TextColor(White);
  Rect(58, 26, 58 + 140, 26 + 140, True);
  TextColor(Black);

  Pixels;
  Solve(2);

  Time := (Frames - Time) / 50;
  Str(Time:0:2, S);
  Title('AoC 2026.03 [' + S + 's]');

  ReadKey;
end.
