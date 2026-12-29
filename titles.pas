program Titles;

{ Shows the title screens for all days one after the other, for taking
  pictures. Each one stays for Seconds seconds, a key moves on immediately. }

{$m 2048}

{$i layer2.pas}
{$i titleprt.pas}

const
  Days = 12;
  Seconds = 5;

var
  D: Integer;

begin
  SetCpuSpeed(3);
  L2Init;

  for D := 1 to Days do
    TitleScreen(D, Seconds);

  Border(7);
  BrightOff;
  TextColor(0);
  TextBackground(7);
  ClrScr;
end.
