program Intro;

{ Only the intro, stays until a key is pressed. See introprt.pas.          }

{$i layer0.pas}
{$i introprt.pas}

begin
  SetCpuSpeed(3);
  LoadIntro;
  PlayIntro(0);
  WhiteScreen;
end.
