program Credits;

{ Only the credits, stays black at the end until a key is pressed.
  Speed, colors and font are in credprt.pas. }

{$i layer0.pas}
{$i credprt.pas}

begin
  SetCpuSpeed(3);
  PlayCredits;
  ReadKey;
  WhiteScreen;
end.
