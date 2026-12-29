{$L bigint.asm}

{ 64-bit signed integers in two's complement, little endian. Add, Sub and
  Mul work modulo 2^64 and are thus identical for signed and unsigned; only
  Div, Cmp, Val and Str care about the sign. Overflows are not detected. }

type
  BigInt = array[0..7] of Byte;

const
  BigZero: BigInt = (0, 0, 0, 0, 0, 0, 0, 0);
  BigMin: BigInt = (0, 0, 0, 0, 0, 0, 0, 128);         { -2^63 }
  BigMax: BigInt = (255, 255, 255, 255, 255, 255, 255, 127); { 2^63 - 1 }
  BigOne: BigInt = (1, 0, 0, 0, 0, 0, 0, 0);
  BigTwo: BigInt = (2, 0, 0, 0, 0, 0, 0, 0);
  BigTen: BigInt = (10, 0, 0, 0, 0, 0, 0, 0);
  BigRootMax: BigInt = ($33, $F3, $04, $B5, 0, 0, 0, 0); { Floor(Sqrt(2^63 - 1)) }

procedure BigAdd(var X, Y: BigInt); register; external 'bigadd';
procedure BigSub(var X, Y: BigInt); register; external 'bigsub';
procedure BigMul(var X, Y: BigInt); register; external 'bigmul';

{ Unsigned division: X := X div Y, Z := X mod Y }
procedure BigDivU(var X, Y, Z: BigInt); register; external 'bigdiv';

{ X := -X }
procedure BigNeg(var X: BigInt);
var
  Y: BigInt;
begin
  Y := BigZero;
  BigSub(Y, X);
  X := Y;
end;

function BigIsNeg(var X: BigInt): Boolean;
begin
  BigIsNeg := X[7] >= 128;
end;

{ Signed division like Pascal's div/mod: the quotient is truncated towards
  0, the remainder has the sign of the dividend.
  X := X div Y, Z := X mod Y }
procedure BigDiv(var X, Y, Z: BigInt);
var
  NX, NY: Boolean;
  D: BigInt;
begin
  NX := BigIsNeg(X);
  NY := BigIsNeg(Y);

  D := Y;
  if NX then BigNeg(X);
  if NY then BigNeg(D);

  BigDivU(X, D, Z);

  if NX <> NY then BigNeg(X);
  if NX then BigNeg(Z);
end;

{ Signed comparison: -1, 0 or 1 (assembler in bigint.asm) }
function BigCmp(var X, Y: BigInt): Integer; register; external 'bigcmp';

{ X := Floor(Sqrt(X)) by bisection, only for X >= 0.
  Invariant: Lo*Lo <= X and (Hi+1)*(Hi+1) > X.
  Hi starts at Min(X, Floor(Sqrt(2^63 - 1))), so that Mid*Mid never runs
  into the sign bit. }
procedure BigSqrt(var X: BigInt);
var
  Lo, Hi, Mid, Sq, R: BigInt;
begin
  Lo := BigZero;
  if BigCmp(X, BigRootMax) < 0 then Hi := X else Hi := BigRootMax;

  while BigCmp(Lo, Hi) < 0 do
  begin
    { Mid := (Lo + Hi + 1) div 2, rounded up so that Lo := Mid makes progress }
    Mid := Lo;
    BigAdd(Mid, Hi);
    BigAdd(Mid, BigOne);
    BigDivU(Mid, BigTwo, R);

    Sq := Mid;
    BigMul(Sq, Mid);

    if BigCmp(Sq, X) <= 0 then
      Lo := Mid
    else
    begin
      Hi := Mid;
      BigSub(Hi, BigOne);
    end;
  end;

  X := Lo;
end;

procedure BigVal(S: String; var X: BigInt);
var
  B, First: Byte;
  Y: BigInt;
  I: Integer;
begin
  X := BigZero;

  First := 1;
  if Length(S) > 0 then
    if S[1] = '-' then First := 2;

  if Length(S) - First < 2 then
  begin
    { At most two digits: fast path without BigMul }
    I := 0;
    for B := First to Length(S) do
      I := I * 10 + Ord(S[B]) - 48;
    X[0] := I;
  end
  else
  begin
    Y := BigZero;

    for B := First to Length(S) do
    begin
      BigMul(X, BigTen);
      Y[0] := Ord(S[B]) - 48;
      BigAdd(X, Y);
    end;
  end;

  if First = 2 then BigNeg(X);
end;

procedure BigStr(X: BigInt; var S: String);
var
  Y: BigInt;
  Neg: Boolean;
begin
  S := '';

  { -2^63 stays negative after BigNeg, but read as unsigned it is
    exactly the absolute value 2^63, hence BigDivU }
  Neg := BigIsNeg(X);
  if Neg then BigNeg(X);

  repeat
    BigDivU(X, BigTen, Y);
    S := '' + Char(48 + Y[0]) + S;
  until BigCmp(X, BigZero) = 0;

  if Neg then S := '-' + S;
end;
