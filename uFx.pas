unit uFx;

{ Delay and reverb effects for Simple Wave Generator v1.5.

  Pure Pascal, no VCL, works on interleaved 16-bit PCM.

  Signal flow (for the selected region of the sound):
    region -> Delay (echoes only) -> + dry -> Reverb (Freeverb style)
  The effects are added on top of the untouched original ("send" style),
  so Mix is the wet level: 0 = no effect, 1 = wet as loud as the original.
  Echo / reverb tails that run past the end of the region are added too
  (the sound becomes longer when the tail goes past its end).
  If the result would clip, the whole sound is scaled down to fit. }

interface

uses
  SysUtils, Math;

type
  TSampleArray = array of SmallInt;   // interleaved 16-bit PCM
  TFloatArray  = array of Double;

  TFxParams = record
    DelayOn: Boolean;
    DelayMs: Double;          // 1 .. 2000 ms
    DelayFeedback: Double;    // 0 .. 0.95
    DelayMix: Double;         // 0 .. 1
    ReverbOn: Boolean;
    ReverbRoom: Double;       // 0 .. 1  (room size / decay)
    ReverbDamp: Double;       // 0 .. 1  (high frequency damping)
    ReverbMix: Double;        // 0 .. 1
  end;

procedure DefaultFxParams(out P: TFxParams);

{ Renders the effects into Dst (Src is not changed).
  StartFrame..EndFrame is the region (frames, EndFrame exclusive).
  Peak = peak of the result, 0..1 (after any scale-down).
  Returns False when nothing was rendered (empty region, no effect on). }
function RenderFx(const Src: TSampleArray; Channels, Rate: Integer;
  StartFrame, EndFrame: Integer; const P: TFxParams;
  out Dst: TSampleArray; out Peak: Double): Boolean;

implementation

const
  MaxTailSec   = 6;          // longest tail that is rendered (seconds)
  SilenceLevel = 2;          // tail is cut when below 2 LSB of 16 bit
  RevInGain    = 0.04;       // reverb input gain (sets the wet level)
  StereoSpread = 23;         // right channel comb/allpass offset (44.1 kHz)

  CombTune: array[0..7] of Integer =
    (1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617);
  AllTune: array[0..3] of Integer =
    (556, 441, 341, 225);

procedure DefaultFxParams(out P: TFxParams);
begin
  P.DelayOn := True;
  P.DelayMs := 250;
  P.DelayFeedback := 0.35;
  P.DelayMix := 0.3;
  P.ReverbOn := True;
  P.ReverbRoom := 0.5;
  P.ReverbDamp := 0.5;
  P.ReverbMix := 0.35;
end;

procedure ZeroFloats(var A: TFloatArray; Len: Integer);
var
  I: Integer;
begin
  SetLength(A, Len);
  for I := 0 to Len - 1 do
    A[I] := 0;
end;

{ feedback delay, echoes only:  Y[i] = X[i-D] + FB * Y[i-D] }
procedure DelayWet(const X: TFloatArray; Len, D: Integer; FB: Double;
  var Y: TFloatArray);
var
  I: Integer;
begin
  ZeroFloats(Y, Len);
  for I := D to Len - 1 do
    Y[I] := X[I - D] + FB * Y[I - D];
end;

{ Freeverb: 8 parallel damped comb filters, then 4 allpass filters in series }
procedure ReverbWet(const X: TFloatArray; Len, Rate, Spread: Integer;
  Room, Damp: Double; var Y: TFloatArray);
var
  CombBuf: array[0..7] of TFloatArray;
  CombLen, CombPos: array[0..7] of Integer;
  CombStore: array[0..7] of Double;
  AllBuf: array[0..3] of TFloatArray;
  AllLen, AllPos: array[0..3] of Integer;
  I, K, Sp: Integer;
  Fb, D1, D2, Inp, Sum, Outp, BufOut, T: Double;
begin
  Fb := 0.7 + Room * 0.28;
  D1 := Damp * 0.4;
  D2 := 1 - D1;
  Sp := Round(Spread * Rate / 44100);

  for K := 0 to 7 do
  begin
    CombLen[K] := Round(CombTune[K] * Rate / 44100) + Sp;
    if CombLen[K] < 1 then CombLen[K] := 1;
    ZeroFloats(CombBuf[K], CombLen[K]);
    CombPos[K] := 0;
    CombStore[K] := 0;
  end;
  for K := 0 to 3 do
  begin
    AllLen[K] := Round(AllTune[K] * Rate / 44100) + Sp;
    if AllLen[K] < 1 then AllLen[K] := 1;
    ZeroFloats(AllBuf[K], AllLen[K]);
    AllPos[K] := 0;
  end;

  ZeroFloats(Y, Len);
  for I := 0 to Len - 1 do
  begin
    Inp := X[I] * RevInGain;
    Sum := 0;
    for K := 0 to 7 do
    begin
      Outp := CombBuf[K][CombPos[K]];
      CombStore[K] := Outp * D2 + CombStore[K] * D1;
      CombBuf[K][CombPos[K]] := Inp + CombStore[K] * Fb;
      Inc(CombPos[K]);
      if CombPos[K] >= CombLen[K] then
        CombPos[K] := 0;
      Sum := Sum + Outp;
    end;
    for K := 0 to 3 do
    begin
      BufOut := AllBuf[K][AllPos[K]];
      T := Sum;
      Sum := BufOut - T;
      AllBuf[K][AllPos[K]] := T + BufOut * 0.5;
      Inc(AllPos[K]);
      if AllPos[K] >= AllLen[K] then
        AllPos[K] := 0;
    end;
    Y[I] := Sum;
  end;
end;

function RenderFx(const Src: TSampleArray; Channels, Rate: Integer;
  StartFrame, EndFrame: Integer; const P: TFxParams;
  out Dst: TSampleArray; out Peak: Double): Boolean;
var
  Frames, RegionLen, MaxTail, WorkLen, LastSig, OutFrames, FadeLen: Integer;
  Ch, I, D, Idx, OutIdx: Integer;
  X, X2, Dly, Rev: TFloatArray;
  Wet: array of TFloatArray;
  V, PeakAbs, Gain, DelayFb: Double;
  R: Integer;
begin
  Result := False;
  Peak := 0;
  SetLength(Dst, 0);
  if (Channels < 1) or (Rate < 1) then
    Exit;
  if not (P.DelayOn or P.ReverbOn) then
    Exit;

  Frames := Length(Src) div Channels;
  if StartFrame < 0 then StartFrame := 0;
  if EndFrame > Frames then EndFrame := Frames;
  RegionLen := EndFrame - StartFrame;
  if RegionLen < 1 then
    Exit;

  DelayFb := P.DelayFeedback;
  if DelayFb < 0 then DelayFb := 0;
  if DelayFb > 0.95 then DelayFb := 0.95;

  MaxTail := MaxTailSec * Rate;
  WorkLen := RegionLen + MaxTail;
  SetLength(Wet, Channels);
  LastSig := RegionLen - 1;      // last region index that carries wet signal

  for Ch := 0 to Channels - 1 do
  begin
    ZeroFloats(X, WorkLen);
    for I := 0 to RegionLen - 1 do
      X[I] := Src[(StartFrame + I) * Channels + Ch];

    ZeroFloats(Wet[Ch], WorkLen);
    SetLength(X2, WorkLen);
    for I := 0 to WorkLen - 1 do
      X2[I] := X[I];

    if P.DelayOn then
    begin
      D := Round(P.DelayMs * Rate / 1000);
      if D < 1 then D := 1;
      DelayWet(X, WorkLen, D, DelayFb, Dly);
      for I := 0 to WorkLen - 1 do
      begin
        Wet[Ch][I] := Dly[I] * P.DelayMix;
        X2[I] := X[I] + Wet[Ch][I];
      end;
    end;

    if P.ReverbOn then
    begin
      ReverbWet(X2, WorkLen, Rate, Ch * StereoSpread, P.ReverbRoom,
        P.ReverbDamp, Rev);
      for I := 0 to WorkLen - 1 do
        Wet[Ch][I] := Wet[Ch][I] + Rev[I] * P.ReverbMix;
    end;

    // find where the audible tail ends
    for I := WorkLen - 1 downto LastSig + 1 do
      if Abs(Wet[Ch][I]) >= SilenceLevel then
      begin
        LastSig := I;
        Break;
      end;
  end;

  // tail still loud when the 6 s limit is hit: fade it out (50 ms)
  if LastSig >= WorkLen - 1 then
  begin
    FadeLen := Round(0.05 * Rate);
    if FadeLen < 1 then FadeLen := 1;
    for Ch := 0 to Channels - 1 do
      for I := 0 to FadeLen - 1 do
      begin
        Idx := WorkLen - 1 - I;
        Wet[Ch][Idx] := Wet[Ch][Idx] * (I / FadeLen);
      end;
  end;

  OutFrames := StartFrame + LastSig + 1;
  if OutFrames < Frames then
    OutFrames := Frames;

  // pass 1: peak of (original + wet)
  PeakAbs := 0;
  for I := 0 to OutFrames - 1 do
    for Ch := 0 to Channels - 1 do
    begin
      V := 0;
      if I < Frames then
        V := Src[I * Channels + Ch];
      Idx := I - StartFrame;
      if (Idx >= 0) and (Idx <= LastSig) then
        V := V + Wet[Ch][Idx];
      if Abs(V) > PeakAbs then
        PeakAbs := Abs(V);
    end;

  Gain := 1;
  if PeakAbs > 32767 then
    Gain := 32767 / PeakAbs;

  // pass 2: write the result
  SetLength(Dst, OutFrames * Channels);
  for I := 0 to OutFrames - 1 do
    for Ch := 0 to Channels - 1 do
    begin
      V := 0;
      if I < Frames then
        V := Src[I * Channels + Ch];
      Idx := I - StartFrame;
      if (Idx >= 0) and (Idx <= LastSig) then
        V := V + Wet[Ch][Idx];
      R := Round(V * Gain);
      if R > 32767 then R := 32767;
      if R < -32768 then R := -32768;
      OutIdx := I * Channels + Ch;
      Dst[OutIdx] := R;
    end;

  Peak := PeakAbs * Gain / 32767;
  if Peak > 1 then Peak := 1;
  Result := True;
end;

end.
