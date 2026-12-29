program Stereo;

{ Stereo test for the Next: three low notes only left, three high ones only
  right, then one on both sides. Repeats until a key is pressed. Uses the ABC
  layout like carols.pas: A left, B center, C right. }

const
  AySelect = $FFFD;            { Select chip or register }
  AyData = $BFFD;              { Write value }

var
  Old8, Old9: Byte;
  Quit: Boolean;

procedure Ay(R, Value: Integer);
begin
  Port[AySelect] := R;
  Port[AyData] := Value;
end;

procedure Wait(Count: Integer);
var
  I: Integer;
begin
  for I := 1 to Count do
    Inline($76);               { HALT: 1/50 second }
end;

{ Tone on channel 0 to 2 (A to C); Period = 110838 / frequency }
procedure Tone(Channel, Period, Count: Integer);
begin
  if Quit then Exit;
  Ay(2 * Channel, Period mod 256);
  Ay(2 * Channel + 1, Period div 256);
  Ay(8 + Channel, 13);
  Wait(Count);
  Ay(8 + Channel, 0);
  Wait(10);
  if KeyPressed then Quit := True;
end;

begin
  Old8 := GetNextReg(8);
  Old9 := GetNextReg(9);
  SetNextReg(8, Old8 and $DF or $02);  { three chips, ABC stereo }
  SetNextReg(9, Old9 and $17);         { no chip in mono }

  Port[AySelect] := $FF;               { Chip 1, both sides on }
  Ay(7, $38);                          { only tones, no noise }
  Ay(8, 0);
  Ay(9, 0);
  Ay(10, 0);

  ClrScr;
  WriteLn('Stereo test, any key stops.');
  WriteLn;

  Quit := False;
  while not Quit do
  begin
    GotoXY(1, 4);
    Write('LEFT  (3 low)   ');
    Tone(0, 424, 25);                  { C4, E4, G4 }
    Tone(0, 336, 25);
    Tone(0, 283, 25);
    Wait(25);

    GotoXY(1, 4);
    Write('RIGHT (3 high)  ');
    Tone(2, 106, 25);                  { C6, E6, G6 }
    Tone(2, 84, 25);
    Tone(2, 71, 25);
    Wait(25);

    GotoXY(1, 4);
    Write('BOTH  (1 long)  ');
    Tone(1, 212, 75);                  { C5 }
    Wait(50);
  end;

  ReadKey;
  SetNextReg(8, Old8);
  SetNextReg(9, Old9);
end.
