program Movie;

{ Everything for the movie in one go: intro, titles for all days, credits.
  Before, between and after the parts the screen is black for Gap seconds,
  so that the recording is easy to cut. A key cuts the current part short,
  while loading only SPACE does.

  Needs intro.scr, intro.l2 and credits.txt in the .run directory. }

{ layer2.pas replaces TextColor, ClrScr etc., so it comes last        }
{$i layer0.pas}
{$i introprt.pas}
{$i credprt.pas}
{$i layer2.pas}
{$i titleprt.pas}

const
  Days = 12;
  Gap = 1;             { Seconds of black between the parts }
  IntroTime = 5;       { Seconds for the finished picture }
  TitleTime = 5;       { Seconds per title }

var
  D: Integer;

begin
  SetCpuSpeed(3);

  LoadIntro;
  WaitSeconds(Gap);
  PlayIntro(IntroTime);
  WaitSeconds(Gap);

  L2InitBlack;
  for D := 1 to Days do
  begin
    TitleScreen(D, TitleTime);
    ClrScr;
    WaitSeconds(Gap);
  end;

  PlayCredits;
  ReadKey;
  WhiteScreen;
end.
