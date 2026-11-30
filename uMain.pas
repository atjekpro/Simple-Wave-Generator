unit uMain;

interface

uses
  Windows, SysUtils, Classes, Math, MMSystem,
  Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, uExpr;

type
  TSampleArray = array of SmallInt;   // interleaved 16-bit PCM

  TPreset = record
    Name: string;
    Dur, X, Y, F: Double;
    Text: string;
  end;

  TfrmMain = class(TForm)
    lblPresets: TLabel;
    lbPresets: TListBox;
    lblExpr: TLabel;
    memoExpr: TMemo;
    lblDuration: TLabel;
    edtDuration: TEdit;
    lblRate: TLabel;
    edtRate: TEdit;
    chkStereo: TCheckBox;
    lblX: TLabel;
    edtX: TEdit;
    lblY: TLabel;
    edtY: TEdit;
    lblF: TLabel;
    edtF: TEdit;
    btnPreview: TButton;
    btnStop: TButton;
    btnExport: TButton;
    lblStatus: TLabel;
    dlgSave: TSaveDialog;
    Label1: TLabel;
    lblWave: TLabel;
    pbWave: TPaintBox;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure lbPresetsClick(Sender: TObject);
    procedure memoExprKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnPreviewClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure pbWavePaint(Sender: TObject);
  private
    FSamples: TSampleArray;
    FRate: Integer;
    FChannels: Integer;
    FWav: TMemoryStream;          // must stay alive while PlaySound plays it
    FPresets: array of TPreset;
    // waveform preview: min/max envelope of the last generated sound
    FPeakLo: array of SmallInt;
    FPeakHi: array of SmallInt;
    FPeakCount: Integer;
    FDur: Double;
    FPeakVal: Double;
    procedure AddPreset(const AName: string; ADur, AX, AY, AF: Double;
      const AText: string);
    procedure LoadPresets;
    procedure WriteWav(S: TStream);
    procedure StopPlay;
    procedure BuildPeaks(Total: Integer);
    function Generate: Boolean;
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

const
  MaxPeaks    = 4096;       // max envelope buckets kept for the waveform
  clWaveBg    = $001A120E;  // colors are BGR ($00BBGGRR)
  clWaveGrid  = $0044342C;
  clWaveAxis  = $006C5446;
  clWaveLine  = $0078E650;
  clWaveText  = $00AFA096;

type
  TWavHeader = packed record
    RiffId: Cardinal;        // 'RIFF'
    RiffSize: Cardinal;
    WaveId: Cardinal;        // 'WAVE'
    FmtId: Cardinal;         // 'fmt '
    FmtSize: Cardinal;
    AudioFormat: Word;
    NumChannels: Word;
    SampleRate: Cardinal;
    ByteRate: Cardinal;
    BlockAlign: Word;
    BitsPerSample: Word;
    DataId: Cardinal;        // 'data'
    DataSize: Cardinal;
  end;

function ParseFloat(const S: string; out V: Double): Boolean;
var
  Code: Integer;
begin
  Val(StringReplace(Trim(S), ',', '.', []), V, Code);
  Result := Code = 0;
end;

function FloatText(V: Double): string;
begin
  // plain text with '.' as decimal separator, shown in the edit boxes
  Str(V:0:3, Result);
  while (Length(Result) > 1) and (Result[Length(Result)] = '0') do
    Delete(Result, Length(Result), 1);
  if (Length(Result) > 0) and (Result[Length(Result)] = '.') then
    Delete(Result, Length(Result), 1);
end;

function CleanSource(const S: string): string;
var
  I: Integer;
begin
  // pasted text from web/chat may contain odd characters; map them to ASCII
  Result := S;
  for I := 1 to Length(Result) do
    case Result[I] of
      #150, #151: Result[I] := '-';
      #160: Result[I] := ' ';
      #215: Result[I] := '*';
      #247: Result[I] := '/';
    end;
end;

function ErrorContext(const Src, Msg: string): string;
var
  P, E, N: Integer;
  Rest: string;
begin
  // Msg ends with '(position N)'; show the text around that position
  Result := '';
  P := Pos('(position ', Msg);
  if P = 0 then
    Exit;
  Rest := Copy(Msg, P + 10, 20);
  E := Pos(')', Rest);
  if E < 2 then
    Exit;
  N := StrToIntDef(Copy(Rest, 1, E - 1), 0);
  if N < 1 then
    Exit;
  Result := '...' + Copy(Src, Max(1, N - 20), 40) + '...';
end;

{ presets }

procedure TfrmMain.AddPreset(const AName: string; ADur, AX, AY, AF: Double;
  const AText: string);
var
  I: Integer;
begin
  I := Length(FPresets);
  SetLength(FPresets, I + 1);
  FPresets[I].Name := AName;
  FPresets[I].Dur := ADur;
  FPresets[I].X := AX;
  FPresets[I].Y := AY;
  FPresets[I].F := AF;
  FPresets[I].Text := AText;
  lbPresets.Items.Add(AName);
end;

procedure TfrmMain.LoadPresets;
begin
  AddPreset('Acex Cricket 1', 1.2, 0, 0, 0,
  '// Acex Cricket 1' + sLineBreak +
  '0.65*(1-exp(-t/0.003))*(1-exp(-t/0.003))' +
  '*(1-(t/1.2)*(t/1.2))*(1-(t/1.2)*(t/1.2))' +
  '*(t<1.2)*sin(2*pi*(5200*t+180*sin(2*pi*35*t)))');

  AddPreset('Acex Cricket 2', 1.2, 0, 0, 0,
  '// Acex Cricket 1 - High Frequency' + sLineBreak +
  '0.65*(1-exp(-t/0.003))*(1-exp(-t/0.003))' +
  '*(1-(t/1.2)*(t/1.2))*(1-(t/1.2)*(t/1.2))' +
  '*(t<1.2)*sin(2*pi*(8500*t+180*sin(2*pi*35*t)))');

  AddPreset('Acex Cricket 3', 1.2, 0, 0, 0,
  '// Acex Cricket 2' + sLineBreak +
  '0.8*(t<1.2)*(1-exp(-t/0.002))' +
  '*(1-exp(-((sin(2*pi*2*t))^8)*100))' +
  '*(0.5+0.5*sin(2*pi*4800*t))' +
  '*sin(2*pi*4800*t)');

  AddPreset('Acex Bass Drop 1', 1.2, 0, 0, 0,
    '// Acex bass drop 1 (short)' + sLineBreak +
    '0.9*(1-exp(-t/0.01))*(1-exp(-t/0.01))*(0.76+0.24*exp(-((t-0.64)/0.22)' + sLineBreak +
    '*((t-0.64)/0.22)))*(1-(t/1.1)*(t/1.1))*(1-(t/1.1)' + sLineBreak +
    '*(t/1.1))*(t<1.1)*sin(2*pi*(223.43*(1-exp(-0.786*t))-45.73*t))');
  AddPreset('Acex Bass Drop 2', 1.6, 0, 0, 0,
    '// Acex bass drop 2' + sLineBreak +
    '0.9*(1-exp(-t/0.012))*(0.73+0.14*exp(-t/0.12)+0.27*exp(-((t-0.87)/0.17)' + sLineBreak +
    '*((t-0.87)/0.17)))*((1+cos(pi*t/1.52))/2)*(t<1.52)' + sLineBreak +
    '*sin(2*pi*(360.7*(1-exp(-0.5826*t))-60.29*t))');
  AddPreset('Acex Bass Drop 2 (boost)', 1.6, 0, 0, 0,
    '// Acex nice bass drop 2 (t = time in seconds)' + sLineBreak +
    '0.5' + sLineBreak +
    '* (1-exp(-t/0.01)) * (1-exp(-t/0.01))' + sLineBreak +
    '* (0.253 + 0.514*exp(-t) + 0.534*exp(-((t-0.873)/0.155)*((t-0.873)/0.155)))' + sLineBreak +
    '* (1-(t/1.48)^9) * (t<1.48)' + sLineBreak +
    '* sin(2*pi*(388.38*(1-exp(-0.5589*t)) - 66.26*t))');
  AddPreset('Acex Bass 1', 4, 0, 0, 0,
    '// Acex bass 1' + sLineBreak +
    '0.8*exp(-0.65*t)*sin(2*pi*(48*t+6*(1-exp(-18*t))))');
  AddPreset('Acex Bass 2', 2, 0, 0, 0,
    '// Acex bass 2' + sLineBreak +
    '0.8*sin(2*pi*55*t)*exp(-2*t)');
  AddPreset('Acex Bass 3', 1.5, 0, 0.9, 45,
    '// Acex Bass 3: f = note (Hz), y = volume. Pitch drops fast then rings out' + sLineBreak +
    'y*tanh(2*sin(2*pi*(f*t + 0.1*f*(1-exp(-t/0.05)))))/0.964' + sLineBreak +
    '* (1-exp(-t/0.002)) * exp(-t/0.9)' + sLineBreak +
    '* (1-(t/(N*T))^8)');

  AddPreset('Acex Pluck', 3.5, 138, 0.9, 55,
  '// Acex Pluck' + sLineBreak +
  'y*exp(-9*t)' +
  '*(sin(2*pi*f*t)+0.8*sin(2*pi*2.01*f*t)+0.55*sin(2*pi*3.02*f*t)+0.35*sin(2*pi*4.03*f*t)+0.2*sin(2*pi*6.1*f*t))' +
  '*(1-exp(-t*500))' +
  '*(1-(t/(N*T))^8)');

  AddPreset('Acex Trance Bass', 3.5, 138, 0.9, 55,
  '// Acex Trance Bass' + sLineBreak +
  'y*exp(-5*t)' +
  '*(sin(2*pi*f*t)+0.55*sin(4*pi*f*t)+0.3*sin(6*pi*f*t)+0.12*sin(8*pi*f*t))' +
  '*(1-exp(-t*180))' +
  '*(1-(t/(N*T))^8)');

  
  AddPreset('Acex Trance offbeat Bass', 3.5, 138, 0.9, 55,
    '//Acex Trance Offbeat Bass: x = BPM, f = note (Hz), y = volume' + sLineBreak +
    'y*(sin(2*pi*f*t) + sin(4*pi*f*t)/2 + sin(6*pi*f*t)/3 + sin(8*pi*f*t)/4)/1.3' + sLineBreak +
    '* ((t*x/60)%1 > 0.5)' + sLineBreak +
    '* tanh(60*((t*x/60)%1 - 0.5))' + sLineBreak +
    '* exp(-6*((t*x/60)%1 - 0.5))' + sLineBreak +
    '* (1-((t*x/60)%1)^6)' + sLineBreak +
    '* (1-(t/(N*T))^8)');

  AddPreset('Acex Trance Mid Bass', 3.5, 138, 0.9, 55,
  '// Trance Mid Bass - Punchy Offbeat' + sLineBreak +
  'y*tanh(2.8*(sin(2*pi*f*t)+0.32*sin(4*pi*f*t)+0.12*sin(6*pi*f*t)))' + sLineBreak +
  '*((t*x/60)%1>0.5)' +
  '*exp(-4.5*((t*x/60)%1-0.5))' +
  '*(1-exp(-((t*x/60)%1-0.5)*90))' +
  '*(1-(t/(N*T))^8)');

  AddPreset('Acex Trance Sub Bass', 3.5, 138, 0.9, 55,
  '// Trance Sub Bass - Deep Offbeat' + sLineBreak +
  'y*(sin(2*pi*f*t)+0.12*sin(4*pi*f*t))' +
  '*((t*x/60)%1>0.5)' +
  '*(1-exp(-((t*x/60)%1-0.5)*100))' +
  '*exp(-2.8*((t*x/60)%1-0.5))' +
  '*(1-(t/(N*T))^8)');

  AddPreset('Acex Psy-Trance Mid Bass', 3.3, 145, 0.9, 50,
  '//Acex Psy-Trance Mid Bass - Bright Rolling' + sLineBreak +
  'y*(sin(2*pi*2*f*t)+0.45*sin(2*pi*4*f*t)+0.25*sin(2*pi*6*f*t)+0.12*sin(2*pi*8*f*t))' + sLineBreak +
  '*((t*x/15)%4>1)' + sLineBreak +
  '*tanh(2.5*(1-exp(-((t*x/15)%1)*50))*sin(2*pi*2*f*t))' + sLineBreak +
  '*exp(-((t*x/15)%1)*6)' + sLineBreak +
  '*(1-(t/(N*T))^8)');

  AddPreset('Acex Psy-Trance Bass', 3.3, 145, 0.9, 50,
  '// Acex Psy-Trance Rolling Bass - Tight and Punchy' + sLineBreak +
  'y*(sin(2*pi*f*t)+0.22*sin(4*pi*f*t)+0.08*sin(6*pi*f*t))' + sLineBreak +
  '*((t*x/15)%4>1)' + sLineBreak +
  '*(1-exp(-((t*x/15)%1)*45))' + sLineBreak +
  '*exp(-((t*x/15)%1)*7)' + sLineBreak +
  '*(1-(t/(N*T))^8)');


  AddPreset('Sub Bass', 2, 0, 0.9, 45,
    '// Sub bass: f = note (Hz), y = volume. Deep sine with a little warmth' + sLineBreak +
    'y*tanh(1.3*sin(2*pi*f*t))/0.862' + sLineBreak +
    '* (1-exp(-t/0.01)) * exp(-t/1.5)' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Reggae Bass', 6.5, 75, 0.9, 55,
    '// Reggae bass: x = BPM, f = root note (Hz), y = volume' + sLineBreak +
    '// notes per bar: root, root, minor 3rd, 5th (edit 3 and 7 for other notes)' + sLineBreak +
    'y*tanh(1.5*sin(2*pi*f*2^((3*((int(t*x/60)%4>1)*(int(t*x/60)%4<3)) + 7*(int(t*x/60)%4>2))/12)*t))/0.905' + sLineBreak +
    '* tanh(40*((t*x/60)%1)) * exp(-1.2*((t*x/60)%1))' + sLineBreak +
    '* (1-((t*x/60)%1)^8)' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Sinus', 2, 0, 0.8, 110,
    '// Sine wave: f = frequency (Hz), y = volume' + sLineBreak +
    'y*sin(2*pi*f*t)' + sLineBreak +
    '* (1-exp(-t/0.005))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Saw', 2, 0, 0.6, 110,
    '// Sawtooth wave: f = frequency (Hz), y = volume' + sLineBreak +
    'y*(2*((t*f)%1) - 1)' + sLineBreak +
    '* (1-exp(-t/0.005))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Triangle', 2, 0, 0.8, 110,
    '// Triangle wave: f = frequency (Hz), y = volume' + sLineBreak +
    'y*(4*abs((t*f)%1 - 0.5) - 1)' + sLineBreak +
    '* (1-exp(-t/0.005))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Ding Dong', 2, 0, 0, 0,
    '// Ding dong (two bells)' + sLineBreak +
    'sin(2*pi*t*725)*exp(-t*5)*(1-exp(-t*30))+(step(t-5)-step(t-.3))' + sLineBreak +
    '*sin(2*pi*(t-.3)*565)*1.3*exp(-(t-.3)*5)*(1-exp(-(t-.3)*30))');
  AddPreset('Beam Fade', 10, 0, 0, 0,
    '// Beam fade' + sLineBreak +
    'sin(5000*t+sin(300*t*t*exp(-t/4))*5)*exp(-t/3)');
  AddPreset('Car Alarm', 2.8, 0.7, 600, 1400,
    '// Car alarm: x = seconds per siren cycle, y = low freq (Hz), f = high freq (Hz)' + sLineBreak +
    'sin(pi*(t%x)/x)*sin(2*pi*(y*t + (exp((t%x)*ln(f-y)/x)-1)/(ln(f-y)/x)))');
  AddPreset('Sonar', 2, 0, 0, 0,
    '// Sonar ping' + sLineBreak +
    'sin(2*pi*t*2000)*exp(-t*3)*(sin(2*pi*3*t)+sin(2*pi*23*t))/2');
  AddPreset('Chord', 2, 0, 0, 220,
    '// Chord: f = root note (Hz)' + sLineBreak +
    '0.3*sin(2*pi*t*f)+0.3*sin(2*pi*t*f*1.2599)+0.3*sin(2*pi*t*f*1.4983)');
  AddPreset('White Noise', 2, 0, 0.5, 0,
    '// White noise: y = volume' + sLineBreak +
    'y*(1-rand(2))' + sLineBreak +
    '* (1-exp(-t/0.005))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Cymbal (crash)', 4, 0, 0.9, 1.2,
    '// Cymbal crash: y = volume, f = decay time (seconds)' + sLineBreak +
    'y*(0.55*(1-rand(2))' + sLineBreak +
    '  + 0.45*tanh(2*(sin(2*pi*3180*t)+sin(2*pi*4470*t)+sin(2*pi*5950*t)+sin(2*pi*7410*t)+sin(2*pi*9120*t)+sin(2*pi*11260*t))/3))' + sLineBreak +
    '* (1-exp(-t/0.001)) * (0.4*exp(-t/(f*0.25)) + 0.6*exp(-t/f))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Hi-Hat', 0.4, 0, 0.9, 0.06,
    '// Hi-hat: y = volume, f = decay time (seconds, try 0.03 to 0.3)' + sLineBreak +
    'y*(0.55*(1-rand(2))' + sLineBreak +
    '  + 0.45*tanh(2*(sin(2*pi*3180*t)+sin(2*pi*4470*t)+sin(2*pi*5950*t)+sin(2*pi*7410*t)+sin(2*pi*9120*t)+sin(2*pi*11260*t))/3))' + sLineBreak +
    '* (1-exp(-t/0.001)) * (0.4*exp(-t/(f*0.25)) + 0.6*exp(-t/f))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Ocean Waves', 12, 6, 0.8, 0,
    '// Ocean waves: x = seconds per wave, y = volume' + sLineBreak +
    'y*(0.1 + 0.9*(0.6*sin(pi*t/x)*sin(pi*t/x) + 0.4*sin(pi*t/(x*1.31)+0.7)*sin(pi*t/(x*1.31)+0.7)))' + sLineBreak +
    '* (0.75*(1-rand(2)) + 0.25*(sin(2*pi*52*t) + sin(2*pi*83*t+1))/2)' + sLineBreak +
    '* (1-exp(-t/0.5))' + sLineBreak +
    '* (1-(t/(N*T))^8)');
  AddPreset('Bird Chirp', 3.6, 0.22, 0.6, 2800,
    '// Bird chirp: f = start pitch (Hz), x = seconds between chirps, y = volume' + sLineBreak +
    '// 3 chirps then a pause (cycle 1.2 s)' + sLineBreak +
    'y*((t%1.2)<0.66)*((t%x)<0.09)*sin(pi*(t%x)/0.09)' + sLineBreak +
    '*sin(2*pi*(f*(t%x) + 8333*(t%x)*(t%x)))');
  AddPreset('Bird Trill', 3, 0, 0.6, 3000,
    '// Bird trill: f = centre pitch (Hz), y = volume' + sLineBreak +
    'y*((t%1.5)<0.9)*sin(pi*(t%1.5)/0.9)' + sLineBreak +
    '*sin(2*pi*f*t + 40*sin(2*pi*25*t))');
end;

procedure TfrmMain.lbPresetsClick(Sender: TObject);
var
  I: Integer;
begin
  I := lbPresets.ItemIndex;
  if (I < 0) or (I >= Length(FPresets)) then
    Exit;
  memoExpr.Lines.Text := FPresets[I].Text;
  edtDuration.Text := FloatText(FPresets[I].Dur);
  edtX.Text := FloatText(FPresets[I].X);
  edtY.Text := FloatText(FPresets[I].Y);
  edtF.Text := FloatText(FPresets[I].F);
  lblStatus.Caption := 'Preset: ' + FPresets[I].Name +
    '  (press Preview to listen)';
end;

procedure TfrmMain.memoExprKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if ssCtrl in Shift then
  begin
    if Key = Ord('V') then
    begin
      memoExpr.PasteFromClipboard;
      Key := 0;
    end
    else if Key = Ord('A') then
    begin
      memoExpr.SelectAll;
      Key := 0;
    end;
  end;
end;

{ form }

procedure TfrmMain.StopPlay;
begin
  PlaySound(nil, 0, 0);          // stop any sound started by PlaySound
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  Randomize;
  FWav := TMemoryStream.Create;
  LoadPresets;
  edtRate.Text := '44100';
  lbPresets.ItemIndex := 0;
  lbPresetsClick(nil);
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  StopPlay;
  FWav.Free;
end;

{ generate }

function TfrmMain.Generate: Boolean;
var
  Expr: TExpression;
  Dur, CX, CY, CF: Double;
  Rate, Total, I, C, P: Integer;
  Src, Line, ClipTxt: string;
  V, Peak, Dt: Double;
  S: SmallInt;
  OldMask: TFPUExceptionMask;
begin
  Result := False;
  StopPlay;
  SetLength(FSamples, 0);
  FPeakCount := 0;
  SetLength(FPeakLo, 0);
  SetLength(FPeakHi, 0);
  pbWave.Invalidate;

  if (not ParseFloat(edtDuration.Text, Dur)) or (Dur < 0.01) or (Dur > 600) then
  begin
    ShowMessage('Duration must be between 0.01 and 600 seconds.');
    Exit;
  end;
  if (not TryStrToInt(Trim(edtRate.Text), Rate)) or (Rate < 8000) or (Rate > 192000) then
  begin
    ShowMessage('Sample rate must be between 8000 and 192000 Hz.');
    Exit;
  end;
  if not (ParseFloat(edtX.Text, CX) and ParseFloat(edtY.Text, CY) and
    ParseFloat(edtF.Text, CF)) then
  begin
    ShowMessage('x, y and f must be numbers.');
    Exit;
  end;

  // join memo lines, strip // comments
  Src := '';
  for I := 0 to memoExpr.Lines.Count - 1 do
  begin
    Line := memoExpr.Lines[I];
    P := Pos('//', Line);
    if P > 0 then
      Line := Copy(Line, 1, P - 1);
    Src := Src + ' ' + Line;
  end;

  Src := CleanSource(Src);
  Expr := TExpression.Create;
  Expr.UserX := CX;
  Expr.UserY := CY;
  Expr.UserF := CF;
  OldMask := SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);
  Screen.Cursor := crHourGlass;
  try
    try
      Expr.Parse(Src);

      if chkStereo.Checked then FChannels := 2 else FChannels := 1;
      FRate := Rate;
      Total := Round(Dur * Rate);
      Dt := 1 / Rate;
      SetLength(FSamples, Total * FChannels);
      Peak := 0;

      for I := 0 to Total - 1 do
      begin
        V := Expr.Eval(I * Dt, I, Total, Dt);
        if IsNan(V) or IsInfinite(V) then
          V := 0;
        if V > 1 then V := 1;
        if V < -1 then V := -1;
        if Abs(V) > Peak then Peak := Abs(V);
        S := Round(V * 32767);
        for C := 0 to FChannels - 1 do
          FSamples[I * FChannels + C] := S;
      end;

      FDur := Dur;
      FPeakVal := Peak;
      BuildPeaks(Total);

      if Peak >= 1 then ClipTxt := '  (clipped!)'
      else if Peak < 0.001 then ClipTxt := '  (SILENT - check expression / x, y, f)'
      else ClipTxt := '';
      lblStatus.Caption := Format('OK: %d samples, %.3f s, peak %.3f%s',
        [Total, Dur, Peak, ClipTxt]);
      Result := True;
    except
      on E: EExprError do
      begin
        SetLength(FSamples, 0);
        FPeakCount := 0;
        lblStatus.Caption := 'Error: ' + E.Message;
        ShowMessage('Expression error: ' + E.Message + sLineBreak + sLineBreak +
          'Near: ' + ErrorContext(Src, E.Message));
      end;
    end;
  finally
    Screen.Cursor := crDefault;
    SetExceptionMask(OldMask);
    Expr.Free;
    pbWave.Invalidate;
  end;
end;

{ waveform preview }

procedure TfrmMain.BuildPeaks(Total: Integer);
var
  B, I, I1, I2, Lo, Hi, V: Integer;
begin
  // min/max envelope of channel 0 in at most MaxPeaks buckets, so painting
  // stays fast even for very long sounds
  FPeakCount := Total;
  if FPeakCount > MaxPeaks then
    FPeakCount := MaxPeaks;
  SetLength(FPeakLo, FPeakCount);
  SetLength(FPeakHi, FPeakCount);
  for B := 0 to FPeakCount - 1 do
  begin
    I1 := Int64(B) * Total div FPeakCount;
    I2 := Int64(B + 1) * Total div FPeakCount - 1;
    Lo := 32767;
    Hi := -32768;
    for I := I1 to I2 do
    begin
      V := FSamples[I * FChannels];
      if V < Lo then Lo := V;
      if V > Hi then Hi := V;
    end;
    FPeakLo[B] := Lo;
    FPeakHi[B] := Hi;
  end;
end;

procedure TfrmMain.pbWavePaint(Sender: TObject);
const
  TimeSteps: array[0..12] of Double =
    (0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100);
var
  Cnv: TCanvas;
  W, H, Mid, HalfH, X, Y, I, K, B, B1, B2, Lo, Hi, Y1, Y2: Integer;
  Step: Double;
  Msg, Info: string;
begin
  Cnv := pbWave.Canvas;
  W := pbWave.Width;
  H := pbWave.Height;
  Mid := H div 2;
  HalfH := Mid - 2;

  Cnv.Brush.Style := bsSolid;
  Cnv.Brush.Color := clWaveBg;
  Cnv.FillRect(Rect(0, 0, W, H));
  Cnv.Font.Name := 'Tahoma';
  Cnv.Font.Size := 7;
  Cnv.Font.Color := clWaveText;
  Cnv.Pen.Style := psSolid;
  Cnv.Pen.Width := 1;

  if FPeakCount = 0 then
  begin
    // nothing generated yet
    Cnv.Pen.Color := clWaveAxis;
    Cnv.MoveTo(0, Mid);
    Cnv.LineTo(W, Mid);
    Msg := 'Waveform preview - press Preview or Export WAV';
    Cnv.Brush.Style := bsClear;
    Cnv.TextOut((W - Cnv.TextWidth(Msg)) div 2,
      Mid - Cnv.TextHeight(Msg) - 2, Msg);
  end
  else
  begin
    // time grid: pick a step that leaves roughly 70 px or more between lines
    Step := TimeSteps[High(TimeSteps)];
    for I := Low(TimeSteps) to High(TimeSteps) do
      if TimeSteps[I] * W / FDur >= 70 then
      begin
        Step := TimeSteps[I];
        Break;
      end;
    Cnv.Brush.Style := bsClear;
    K := 0;
    while K * Step <= FDur + 1E-9 do
    begin
      X := Round(K * Step / FDur * (W - 1));
      Cnv.Pen.Color := clWaveGrid;
      Cnv.MoveTo(X, 0);
      Cnv.LineTo(X, H);
      Cnv.TextOut(X + 3, H - Cnv.TextHeight('0') - 1,
        Format('%gs', [K * Step]));
      Inc(K);
    end;

    // amplitude grid: +1, +0.5, 0, -0.5, -1
    for I := -2 to 2 do
    begin
      Y := Mid - I * HalfH div 2;
      if I = 0 then
        Cnv.Pen.Color := clWaveAxis
      else
        Cnv.Pen.Color := clWaveGrid;
      Cnv.MoveTo(0, Y);
      Cnv.LineTo(W, Y);
    end;
    Cnv.TextOut(3, Mid - HalfH + 1, '+1');
    Cnv.TextOut(3, Mid + HalfH - Cnv.TextHeight('0') - 1, '-1');

    // waveform: one vertical min..max bar per pixel column
    for X := 0 to W - 1 do
    begin
      B1 := X * FPeakCount div W;
      B2 := (X + 1) * FPeakCount div W - 1;
      if B2 < B1 then B2 := B1;
      if B2 >= FPeakCount then B2 := FPeakCount - 1;
      Lo := 32767;
      Hi := -32768;
      for B := B1 to B2 do
      begin
        if FPeakLo[B] < Lo then Lo := FPeakLo[B];
        if FPeakHi[B] > Hi then Hi := FPeakHi[B];
      end;
      Y1 := Mid - Round(Hi / 32767 * HalfH);
      Y2 := Mid - Round(Lo / 32767 * HalfH);
      if (Hi >= 32767) or (Lo <= -32767) then
        Cnv.Pen.Color := clRed            // clipped
      else
        Cnv.Pen.Color := clWaveLine;
      Cnv.MoveTo(X, Y1);
      Cnv.LineTo(X, Y2 + 1);
    end;

    // info line (top right)
    if FChannels = 2 then Info := 'stereo' else Info := 'mono';
    Info := Format('%.2f s   %d Hz   %s   peak %.3f',
      [FDur, FRate, Info, FPeakVal]);
    Cnv.Brush.Style := bsClear;
    Cnv.TextOut(W - Cnv.TextWidth(Info) - 6, 2, Info);
  end;

  // frame
  Cnv.Brush.Style := bsClear;
  Cnv.Pen.Color := clWaveAxis;
  Cnv.Rectangle(0, 0, W, H);
end;

{ buttons }

procedure TfrmMain.btnPreviewClick(Sender: TObject);
begin
  if not Generate then
    Exit;
  FWav.Clear;
  WriteWav(FWav);
  // async + memory: FWav must not be freed/changed while playing
  if not PlaySound(PChar(FWav.Memory), 0, SND_MEMORY or SND_ASYNC or SND_NODEFAULT) then
    ShowMessage('Cannot play this sound (try another sample rate, e.g. 44100).');
end;

procedure TfrmMain.btnStopClick(Sender: TObject);
begin
  StopPlay;
end;

procedure TfrmMain.btnExportClick(Sender: TObject);
var
  FS: TFileStream;
begin
  if not Generate then
    Exit;
  if dlgSave.Execute then
  begin
    FS := TFileStream.Create(dlgSave.FileName, fmCreate);
    try
      WriteWav(FS);
    finally
      FS.Free;
    end;
    lblStatus.Caption := 'Saved: ' + dlgSave.FileName;
  end;
end;

procedure TfrmMain.WriteWav(S: TStream);
var
  H: TWavHeader;
  DataBytes: Cardinal;
begin
  DataBytes := Cardinal(Length(FSamples)) * SizeOf(SmallInt);

  H.RiffId := $46464952;                    // 'RIFF'
  H.RiffSize := SizeOf(H) - 8 + DataBytes;
  H.WaveId := $45564157;                    // 'WAVE'
  H.FmtId := $20746D66;                     // 'fmt '
  H.FmtSize := 16;
  H.AudioFormat := 1;                       // PCM
  H.NumChannels := FChannels;
  H.SampleRate := FRate;
  H.BitsPerSample := 16;
  H.BlockAlign := FChannels * 2;
  H.ByteRate := Cardinal(FRate) * H.BlockAlign;
  H.DataId := $61746164;                    // 'data'
  H.DataSize := DataBytes;

  S.WriteBuffer(H, SizeOf(H));
  S.WriteBuffer(FSamples[0], DataBytes);
end;

procedure TfrmMain.btnClearClick(Sender: TObject);
begin
   memoExpr.Clear;
end;

end.
