program Day05;

{$m 2048}

{$i layer2.pas}
{$i advent.pas}

type
  ButtonKind = (bkAdd, bkMul, bkDiv, bkRep, bkOct, bkBak);

  ButtonType = record
    Kind: ButtonKind;
    Arg1, Arg2: Char;
  end;

var
  Buttons: array[0..9] of ButtonType;
  NumButtons: Integer;
  Part1, Time: Real;
  Numbers: array[0..1249] of Byte;
  Queue: array[0..9999] of Integer;
  S: String[6];

const
  Colors: array[0..8] of Byte = (
    Blue, Red, Magenta, Green, Cyan, Yellow, White, Black, Orange
  );

function GetNumber(N: Integer): Boolean;
begin
  GetNumber := (Numbers[N shr 3] and (1 shl (N and 7))) <> 0;
end;

procedure PutNumber(N: Integer);
var
  X, Y: Integer;
begin
  Numbers[N shr 3] := Numbers[N shr 3] or (1 shl (N and 7));
  X := 130 + (N mod 125);
  Y := 12 + (N div 125) * 2;
  Plot(X, Y);
end;

function Contrast(Color: Integer): Integer;
begin
  if Color < 4 then
    Contrast := White
  else
    Contrast := Black;
end;

function ButtonToStr(I: Integer): String;
begin
  with Buttons[I] do
    case Kind of
      bkAdd: Exit('' + Arg1);
      bkMul: Exit('*' + Arg1);
      bkDiv: Exit('/' + Arg1);
      bkRep: Exit('' + Arg1 + '->' + Arg2);
      bkOct: Exit('oct');
      bkBak: Exit('bksp');
    end;
end;

procedure DrawKey(I: Integer; Active: Boolean);
var
  KX, KY, X1, Y1, X2, Y2, L: Integer;
  T: String[8];
  Color, Back: Integer;
begin
  Color := Colors[I];
  Back := Contrast(Color);

  KX := 8 + (I mod 3) * 40;
  KY := 56 + (I div 3) * 24;

  X1 := KX - 3;
  Y1 := KY - 3;
  X2 := KX + 34;
  Y2 := KY + 10;

  TextColor(Black);
  Rect(X1, Y1, X2, Y2, False);

  if Active then
  begin
    BrightOn;
    TextColor(Back);
    TextBackground(Color);
  end
  else
  begin
    TextColor(Back);
    TextBackground(Color);
    BrightOff;
  end;

  GotoXY(2 + (I mod 3) * 5, 8 + (I div 3) * 3);
  Write(ButtonToStr(I):4);

  TextColor(Black);
  TextBackground(White);
  BrightOff;
end;

procedure DrawKeypad;
var
  I: Integer;
begin
  for I := 0 to NumButtons - 1 do
    DrawKey(I, False);
end;

function Octal(I: Integer): Integer;
var
  J, M: Integer;
begin
  J := 0;
  M := 1;

  while I <> 0 do
  begin
    J := J + M * (I and 7);
    M := M * 10;
    I := I shr 3;
  end;

  Octal := J;
end;

procedure Load(FileName: String);
var
  T: Text;
  S: String;
  I, P, Q: Byte;

  procedure Error(I: Integer);
  begin
    WriteLn('Parse error at ', I, ', giving up.');
    Halt;
  end;

begin
  OpenInput(T, FileName);
  ReadLn(T, S);
  Close(T);

  Part1 := 0;

  S := S + '$';

  P := 1;
  while S[P] <> '$' do
  begin
    while S[P] = ' ' do
      Inc(P);

    if S[P] <> '[' then
      Error(P);

    Inc(P);
    Q := P;
    while S[Q] <> ']' do
      Inc(Q);

    with Buttons[NumButtons] do
    begin
      case Q - P of
        1:  begin
              Kind := bkAdd;
              Arg1 := S[P];
            end;

        2:  begin
              Arg1 := S[P + 1];
              if S[P] = '*' then
                Kind := bkMul
              else if S[P] = '/' then
                Kind := bkDiv
              else
                Error(P);
             end;
        3:  begin
              if Copy(S, P, Q - P) = 'oct' then
                Kind := bkOct
              else
                Error(P);
            end;
        4:  begin
              if Copy(S, P, Q - P) = 'bksp' then
                Kind := bkBak
              else if Copy(S, P + 1, Q - P - 2) = '->' then
              begin
                Kind := bkRep;
                Arg1 := S[P];
                Arg2 := S[P + 3];
              end
              else
                Error(P);
            end;
        else
          Error(P);
      end;

      Inc(NumButtons);
      P := Q + 1;
    end;
  end;
end;

function Apply(I, Value: Integer): Integer;
var
  J, D, Value2: Integer;
begin
  Apply := -1;

  with Buttons[I] do
  begin
    D := Ord(Arg1) - 48;

    case Kind of
      bkAdd: if Value <= 999 then
               Apply := Value * 10 + D;
      bkMul: if (D = 0) or (Value <= 9999 div D) then
               Apply := Value * D;
      bkDiv: if D <> 0 then
               Apply := Value div D;
      bkRep: begin
               Str(Value, S);
               for J := 1 to Length(S) do
                 if S[J] = Arg1 then
                   S[J] := Arg2;
               Val(S, Value2);
               Apply := Value2;
             end;
      bkOct: if Value < 4096 then (* 10000 oct *)
               Apply := Octal(Value);
      bkBak: Apply := Value div 10;
    end;
  end;
end;

procedure Bfs;
var
  Head, Tail, LevelEnd, Steps, I, P, V2: Integer;
  Color: Byte;
  Sum: Real;
begin
  Sum := 0;

  Head := 0;
  Tail := 0;
  Queue[Tail] := 0;
  Inc(Tail);

  GotoXY(1, 20);
  Write('Part 1: ');
  GotoXY(1, 21);
  Write('Part 2: ');

  Steps := 0;
  while Head < Tail do
  begin
    GotoXY(1, 3);
    Write('Rounds: ', Steps + 1);

    LevelEnd := Tail;

    for I := 0 to NumButtons - 1 do
    begin
      DrawKey(I, True);
      TextColor(Colors[I]);
      BrightOn;

      for P := Head to LevelEnd - 1 do
      begin
        V2 := Apply(I, Queue[P]);
        if (V2 >= 0) and (V2 <= 9999) then
          if not GetNumber(V2) then
          begin
            PutNumber(V2);
            Sum := Sum + V2;
            Queue[Tail] := V2;
            Inc(Tail);
          end;
      end;

      DrawKey(I, False);

      if CounterDue then
      begin
        if Steps < 3 then ShowCounter(9, 20, 0, Sum);
        ShowCounter(9, 21, 0, Sum);
      end;

      CheckBreak;
    end;

    Head := LevelEnd;
    Inc(Steps);

    if Steps = 3 then ShowCounter(9, 20, 0, Sum);
  end;

  ShowCounter(9, 21, 0, Sum);
end;

begin
  SetCpuSpeed(3);
  L2Init;
  ClrScr;
  Title('AoC 2026.05');


  Time := Frames;

  Load('../day05.txt');
  DrawKeypad;

  Bfs;

  Time := (Frames - Time) / 50;
  Str(Time:0:2, S);

  Title('AoC 2026.05 [' + S + 's]');

  ReadKey;
end.
