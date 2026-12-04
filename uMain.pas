unit uMain;

interface

uses
  Windows, SysUtils, Classes, Math, MMSystem,
  Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, uExpr, uFx, uJson;

type
  TPeakArray = array of SmallInt;

  TPreset = record
    Name: string;
    Dur, X, Y, F: Double;
    Text: string;
  end;

  TfrmMain = class(TForm)
    lblPresets: TLabel;
    lbPresets: TListBox;
    btnPresetSave: TButton;
    btnPresetDelete: TButton;
    btnPresetLoad: TButton;
    btnPresetExport: TButton;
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
    btnGenerate: TButton;
    btnPreview: TButton;
    btnStop: TButton;
    btnExport: TButton;
    btnClear: TButton;
    btnReverse: TButton;
    lblStatus: TLabel;
    dlgSave: TSaveDialog;
    dlgJsonSave: TSaveDialog;
    dlgJsonOpen: TOpenDialog;
    Label1: TLabel;
    lblWave: TLabel;
    lblSel: TLabel;
    pbWave: TPaintBox;
    gbFx: TGroupBox;
    chkDelay: TCheckBox;
    lblDelayTime: TLabel;
    edtDelayTime: TEdit;
    lblDelayFb: TLabel;
    edtDelayFb: TEdit;
    lblDelayMix: TLabel;
    edtDelayMix: TEdit;
    chkReverb: TCheckBox;
    lblRevRoom: TLabel;
    edtRevRoom: TEdit;
    lblRevDamp: TLabel;
    edtRevDamp: TEdit;
    lblRevMix: TLabel;
    edtRevMix: TEdit;
    btnFxPreview: TButton;
    btnFxApply: TButton;
    btnFxDefault: TButton;
    lblFxInfo: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure lbPresetsClick(Sender: TObject);
    procedure memoExprKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GenInputChange(Sender: TObject);
    procedure FxParamChange(Sender: TObject);
    procedure btnGenerateClick(Sender: TObject);
    procedure btnPreviewClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnReverseClick(Sender: TObject);
    procedure btnPresetSaveClick(Sender: TObject);
    procedure btnPresetDeleteClick(Sender: TObject);
    procedure btnPresetLoadClick(Sender: TObject);
    procedure btnPresetExportClick(Sender: TObject);
    procedure btnFxPreviewClick(Sender: TObject);
    procedure btnFxApplyClick(Sender: TObject);
    procedure btnFxDefaultClick(Sender: TObject);
    procedure pbWavePaint(Sender: TObject);
    procedure pbWaveMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pbWaveMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pbWaveMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FReady: Boolean;              // True once FormCreate has finished
    FDirty: Boolean;              // generator inputs changed since last Generate
    FSamples: TSampleArray;       // current sound (original or with FX applied)
    FRate: Integer;
    FChannels: Integer;
    FWav: TMemoryStream;          // must stay alive while PlaySound plays it
    FPresets: array of TPreset;
    // waveform preview: min/max envelope of the current sound
    FPeakLo: TPeakArray;
    FPeakHi: TPeakArray;
    FPeakCount: Integer;
    FDur: Double;
    FPeakVal: Double;
    FFxApplied: Boolean;
    // temporary effect preview (not part of the sound until Apply)
    FTemp: TSampleArray;
    FTempOn: Boolean;
    FTmpLo: TPeakArray;
    FTmpHi: TPeakArray;
    FTmpCount: Integer;
    FTmpDur: Double;
    FTmpPeak: Double;
    // start / end selection (seconds)
    FHasSel: Boolean;
    FSelStart: Double;
    FSelEnd: Double;
    // real-time play position (cursor on the waveform)
    FTimer: TTimer;
    FPlaying: Boolean;
    FPlayStart: Cardinal;         // GetTickCount when playback started
    FPlayDur: Double;             // length of the sound being played (s)
    FPlayPos: Double;             // current position (s)
    FDragging: Boolean;
    FDragMoved: Boolean;
    FAnchorT: Double;
    FAnchorX: Integer;
    procedure AddPreset(const AName: string; ADur, AX, AY, AF: Double;
      const AText: string);
    function FindPreset(const AName: string): Integer;
    function StoreUserPreset(const AName: string; ADur, AX, AY, AF: Double;
      const AText: string): Integer;
    function PresetsToJson: string;
    function ImportPresetsText(const Txt: string): Integer;
    procedure LoadAppPresets;
    procedure PersistPresets;
    procedure WriteWav(S: TStream; const Smp: TSampleArray);
    procedure StopPlay;
    procedure StartPlay(const Smp: TSampleArray);
    procedure PlayTimer(Sender: TObject);
    procedure BuildPeaks(const Smp: TSampleArray; var Lo, Hi: TPeakArray;
      out Cnt: Integer);
    procedure Complain(Quiet: Boolean; const Msg: string);
    function Generate(Quiet: Boolean): Boolean;
    function EnsureSound: Boolean;
    procedure InvalidateTemp;
    procedure ClearSelection;
    procedure UpdateSelInfo;
    function DispDur: Double;
    function PixelToTime(X: Integer): Double;
    procedure GetTargetRange(out S, E: Integer);
    function ReadFxParams(out P: TFxParams): Boolean;
    procedure SetFxDefaults;
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

const
  AppVersion  = '1.6';
  PresetFile  = 'presets.json';   // all presets, kept next to the program
  MaxPeaks    = 4096;       // max envelope buckets kept for the waveform
  clWaveBg    = $001A120E;  // colors are BGR ($00BBGGRR)
  clWaveGrid  = $0044342C;
  clWaveAxis  = $006C5446;
  clWaveLine  = $0078E650;
  clWaveText  = $00AFA096;
  clWaveFx    = $0040B0FF;  // waveform of a temporary effect preview (orange)
  clWaveSel   = $00503A2A;  // selected region background
  clWaveMark  = $0000D7FF;  // Start / End markers (gold)
  clWavePos   = $00FFFFFF;  // real-time play position (white)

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

function ReadTextFile(const AFileName: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.LoadFromFile(AFileName);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure WriteTextFile(const AFileName, AText: string);
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Text := AText;
    SL.SaveToFile(AFileName);
  finally
    SL.Free;
  end;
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

function TfrmMain.FindPreset(const AName: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FPresets) do
    if CompareText(FPresets[I].Name, AName) = 0 then
    begin
      Result := I;
      Exit;
    end;
end;

function TfrmMain.StoreUserPreset(const AName: string; ADur, AX, AY, AF: Double;
  const AText: string): Integer;
begin
  // adds a preset, or replaces the preset with the same name
  Result := FindPreset(AName);
  if Result < 0 then
  begin
    AddPreset(AName, ADur, AX, AY, AF, AText);
    Result := High(FPresets);
  end
  else
  begin
    FPresets[Result].Name := AName;
    FPresets[Result].Dur := ADur;
    FPresets[Result].X := AX;
    FPresets[Result].Y := AY;
    FPresets[Result].F := AF;
    FPresets[Result].Text := AText;
    lbPresets.Items[Result] := AName;
  end;
end;

function TfrmMain.PresetsToJson: string;
var
  I, N: Integer;
begin
  // every preset in the list is written
  Result := '{' + sLineBreak +
    '  "app": "Simple Wave Generator",' + sLineBreak +
    '  "version": ' + JsonQuote(AppVersion) + ',' + sLineBreak +
    '  "presets": [';
  N := 0;
  for I := 0 to High(FPresets) do
  begin
    if N > 0 then
      Result := Result + ',';
    Inc(N);
    Result := Result + sLineBreak + '    {' + sLineBreak +
      '      "name": ' + JsonQuote(FPresets[I].Name) + ',' + sLineBreak +
      '      "duration": ' + JsonNum(FPresets[I].Dur) + ',' + sLineBreak +
      '      "x": ' + JsonNum(FPresets[I].X) + ',' + sLineBreak +
      '      "y": ' + JsonNum(FPresets[I].Y) + ',' + sLineBreak +
      '      "f": ' + JsonNum(FPresets[I].F) + ',' + sLineBreak +
      '      "expression": ' + JsonQuote(FPresets[I].Text) + sLineBreak +
      '    }';
  end;
  if N > 0 then
    Result := Result + sLineBreak + '  ';
  Result := Result + ']' + sLineBreak + '}' + sLineBreak;
end;

function TfrmMain.ImportPresetsText(const Txt: string): Integer;
var
  Root, List, It: TJsonValue;
  I: Integer;
  PName, PText: string;
  PDur: Double;
begin
  Result := 0;
  Root := JsonParse(Txt);
  try
    if Root.Kind = jkArr then
      List := Root
    else
      List := Root.Find('presets');
    if (List = nil) or (List.Kind <> jkArr) then
      raise EJsonError.Create('No "presets" list found in this file');
    for I := 0 to List.Count - 1 do
    begin
      It := List.Item(I);
      if It.Kind <> jkObj then
        Continue;
      PName := Trim(It.StrOf('name', ''));
      PText := It.StrOf('expression', '');
      if (PName = '') or (Trim(PText) = '') then
        Continue;
      PDur := It.NumOf('duration', 1);
      if (PDur < 0.01) or (PDur > 600) then
        PDur := 1;
      StoreUserPreset(PName, PDur, It.NumOf('x', 0), It.NumOf('y', 0),
        It.NumOf('f', 0), PText);
      Inc(Result);
    end;
  finally
    Root.Free;
  end;
end;

procedure TfrmMain.LoadAppPresets;
var
  Path: string;
begin
  Path := ExtractFilePath(ParamStr(0)) + PresetFile;
  if not FileExists(Path) then
  begin
    lblStatus.Caption := PresetFile + ' not found next to the program - no presets loaded';
    Exit;
  end;
  try
    ImportPresetsText(ReadTextFile(Path));
  except
    on E: Exception do
      ShowMessage('Could not read ' + PresetFile + ':' + sLineBreak + E.Message);
  end;
end;

procedure TfrmMain.PersistPresets;
begin
  // keeps all presets in presets.json next to the program
  try
    WriteTextFile(ExtractFilePath(ParamStr(0)) + PresetFile, PresetsToJson);
  except
    on E: Exception do
      lblStatus.Caption := 'Could not write ' + PresetFile + ': ' + E.Message;
  end;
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
  // auto generate: the waveform shows up right away (press Preview to listen)
  Generate(True);
  lblStatus.Caption := 'Preset: ' + FPresets[I].Name + '  -  ' +
    lblStatus.Caption;
end;

procedure TfrmMain.btnPresetSaveClick(Sender: TObject);
var
  PName: string;
  Dur, CX, CY, CF: Double;
  Idx: Integer;
begin
  if Trim(memoExpr.Text) = '' then
  begin
    ShowMessage('The expression is empty - nothing to save.');
    Exit;
  end;
  if not (ParseFloat(edtDuration.Text, Dur) and ParseFloat(edtX.Text, CX) and
    ParseFloat(edtY.Text, CY) and ParseFloat(edtF.Text, CF)) then
  begin
    ShowMessage('Duration, x, y and f must be numbers.');
    Exit;
  end;
  PName := '';
  Idx := lbPresets.ItemIndex;
  if (Idx >= 0) and (Idx < Length(FPresets)) then
    PName := FPresets[Idx].Name;
  if not InputQuery('Save preset', 'Preset name:', PName) then
    Exit;
  PName := Trim(PName);
  if PName = '' then
    Exit;
  Idx := FindPreset(PName);
  if Idx >= 0 then
  begin
    if MessageDlg('Replace the preset "' + PName + '"?', mtConfirmation,
      [mbYes, mbNo], 0) <> mrYes then
      Exit;
  end;
  Idx := StoreUserPreset(PName, Dur, CX, CY, CF, memoExpr.Text);
  lbPresets.ItemIndex := Idx;
  lblStatus.Caption := 'Preset saved: ' + PName;
  PersistPresets;
end;

procedure TfrmMain.btnPresetDeleteClick(Sender: TObject);
var
  Idx, I: Integer;
begin
  Idx := lbPresets.ItemIndex;
  if (Idx < 0) or (Idx >= Length(FPresets)) then
  begin
    ShowMessage('Select a preset first.');
    Exit;
  end;
  if MessageDlg('Delete the preset "' + FPresets[Idx].Name + '"?',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  for I := Idx to High(FPresets) - 1 do
    FPresets[I] := FPresets[I + 1];
  SetLength(FPresets, Length(FPresets) - 1);
  lbPresets.Items.Delete(Idx);
  lblStatus.Caption := 'Preset deleted';
  PersistPresets;
end;

procedure TfrmMain.btnPresetExportClick(Sender: TObject);
var
  N: Integer;
begin
  N := Length(FPresets);
  if N = 0 then
  begin
    ShowMessage('There are no presets yet. Use "Save Preset" first.');
    Exit;
  end;
  if dlgJsonSave.Execute then
  begin
    try
      WriteTextFile(dlgJsonSave.FileName, PresetsToJson);
      lblStatus.Caption := Format('%d preset(s) saved to %s',
        [N, dlgJsonSave.FileName]);
    except
      on E: Exception do
        ShowMessage('Cannot save presets: ' + E.Message);
    end;
  end;
end;

procedure TfrmMain.btnPresetLoadClick(Sender: TObject);
var
  N: Integer;
begin
  if dlgJsonOpen.Execute then
  begin
    try
      N := ImportPresetsText(ReadTextFile(dlgJsonOpen.FileName));
    except
      on E: Exception do
      begin
        ShowMessage('Cannot load presets: ' + E.Message);
        Exit;
      end;
    end;
    if N = 0 then
      ShowMessage('No valid presets found in this file.')
    else
    begin
      lblStatus.Caption := Format('%d preset(s) loaded from %s',
        [N, dlgJsonOpen.FileName]);
      PersistPresets;
    end;
  end;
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

procedure TfrmMain.GenInputChange(Sender: TObject);
begin
  // expression, duration, rate, x, y, f or stereo changed: the sound is stale
  if not FReady then
    Exit;
  FDirty := True;
  InvalidateTemp;
end;

procedure TfrmMain.FxParamChange(Sender: TObject);
begin
  // a changed effect setting makes the temporary preview obsolete
  if not FReady then
    Exit;
  InvalidateTemp;
end;

{ form }

procedure TfrmMain.StopPlay;
begin
  PlaySound(nil, 0, 0);          // stop any sound started by PlaySound
  if FTimer <> nil then
    FTimer.Enabled := False;
  if FPlaying then
  begin
    FPlaying := False;
    pbWave.Invalidate;           // remove the cursor
  end;
end;

procedure TfrmMain.StartPlay(const Smp: TSampleArray);
begin
  // plays Smp (async, from memory) and starts the position cursor
  StopPlay;
  FWav.Clear;
  WriteWav(FWav, Smp);
  if not PlaySound(PChar(FWav.Memory), 0, SND_MEMORY or SND_ASYNC or SND_NODEFAULT) then
  begin
    ShowMessage('Cannot play this sound (try another sample rate, e.g. 44100).');
    Exit;
  end;
  FPlayDur := (Length(Smp) div FChannels) / FRate;
  FPlayPos := 0;
  FPlayStart := GetTickCount;
  FPlaying := True;
  FTimer.Enabled := True;
  pbWave.Invalidate;
end;

procedure TfrmMain.PlayTimer(Sender: TObject);
begin
  if not FPlaying then
  begin
    FTimer.Enabled := False;
    Exit;
  end;
  FPlayPos := (GetTickCount - FPlayStart) / 1000;   // unsigned: safe on wrap
  if FPlayPos >= FPlayDur then
  begin
    FPlaying := False;           // finished: cursor disappears
    FTimer.Enabled := False;
  end;
  pbWave.Invalidate;
end;

procedure TfrmMain.SetFxDefaults;
var
  P: TFxParams;
begin
  DefaultFxParams(P);
  chkDelay.Checked := P.DelayOn;
  edtDelayTime.Text := FloatText(P.DelayMs);
  edtDelayFb.Text := FloatText(P.DelayFeedback * 100);
  edtDelayMix.Text := FloatText(P.DelayMix * 100);
  chkReverb.Checked := P.ReverbOn;
  edtRevRoom.Text := FloatText(P.ReverbRoom * 100);
  edtRevDamp.Text := FloatText(P.ReverbDamp * 100);
  edtRevMix.Text := FloatText(P.ReverbMix * 100);
end;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  DoubleBuffered := true;
  Caption := 'Simple Wave Generator v' + AppVersion;
  Randomize;
  FWav := TMemoryStream.Create;
  FTimer := TTimer.Create(Self);  // moves the play-position cursor
  FTimer.Enabled := False;
  FTimer.Interval := 25;
  FTimer.OnTimer := PlayTimer;
  LoadAppPresets;                 // all presets come from presets.json
  edtRate.Text := '44100';
  SetFxDefaults;
  btnFxApply.Enabled := False;
  FDirty := True;
  if lbPresets.Items.Count > 0 then
  begin
    lbPresets.ItemIndex := 0;
    lbPresetsClick(nil);
  end;
  FReady := True;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  FTimer.Enabled := False;
  StopPlay;
  FWav.Free;
end;

{ generate }

procedure TfrmMain.Complain(Quiet: Boolean; const Msg: string);
begin
  lblStatus.Caption := 'Error: ' + Msg;
  if not Quiet then
    ShowMessage(Msg);
end;

function TfrmMain.Generate(Quiet: Boolean): Boolean;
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
  FFxApplied := False;
  FDragging := False;
  FHasSel := False;
  InvalidateTemp;
  UpdateSelInfo;
  pbWave.Invalidate;

  if (not ParseFloat(edtDuration.Text, Dur)) or (Dur < 0.01) or (Dur > 600) then
  begin
    Complain(Quiet, 'Duration must be between 0.01 and 600 seconds.');
    Exit;
  end;
  if (not TryStrToInt(Trim(edtRate.Text), Rate)) or (Rate < 8000) or (Rate > 192000) then
  begin
    Complain(Quiet, 'Sample rate must be between 8000 and 192000 Hz.');
    Exit;
  end;
  if not (ParseFloat(edtX.Text, CX) and ParseFloat(edtY.Text, CY) and
    ParseFloat(edtF.Text, CF)) then
  begin
    Complain(Quiet, 'x, y and f must be numbers.');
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
      BuildPeaks(FSamples, FPeakLo, FPeakHi, FPeakCount);
      FDirty := False;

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
        if not Quiet then
          ShowMessage('Expression error: ' + E.Message + sLineBreak + sLineBreak +
            'Near: ' + ErrorContext(Src, E.Message));
      end;
    end;
  finally
    Screen.Cursor := crDefault;
    SetExceptionMask(OldMask);
    Expr.Free;
    UpdateSelInfo;
    pbWave.Invalidate;
  end;
end;

function TfrmMain.EnsureSound: Boolean;
begin
  // use the current sound (it may carry applied effects); regenerate only
  // when the generator inputs changed or there is no sound yet
  if FDirty or (Length(FSamples) = 0) then
    Result := Generate(False)
  else
    Result := True;
end;

procedure TfrmMain.InvalidateTemp;
begin
  if FTempOn then
  begin
    FTempOn := False;
    SetLength(FTemp, 0);
    SetLength(FTmpLo, 0);
    SetLength(FTmpHi, 0);
    FTmpCount := 0;
    pbWave.Invalidate;
  end;
  btnFxApply.Enabled := False;
end;

{ waveform preview }

procedure TfrmMain.BuildPeaks(const Smp: TSampleArray; var Lo, Hi: TPeakArray;
  out Cnt: Integer);
var
  B, I, I1, I2, Mn, Mx, V, Total: Integer;
begin
  // min/max envelope of channel 0 in at most MaxPeaks buckets, so painting
  // stays fast even for very long sounds
  Total := Length(Smp) div FChannels;
  Cnt := Total;
  if Cnt > MaxPeaks then
    Cnt := MaxPeaks;
  SetLength(Lo, Cnt);
  SetLength(Hi, Cnt);
  for B := 0 to Cnt - 1 do
  begin
    I1 := Int64(B) * Total div Cnt;
    I2 := Int64(B + 1) * Total div Cnt - 1;
    Mn := 32767;
    Mx := -32768;
    for I := I1 to I2 do
    begin
      V := Smp[I * FChannels];
      if V < Mn then Mn := V;
      if V > Mx then Mx := V;
    end;
    Lo[B] := Mn;
    Hi[B] := Mx;
  end;
end;

procedure TfrmMain.ClearSelection;
begin
  FHasSel := False;
  FSelStart := 0;
  FSelEnd := 0;
  UpdateSelInfo;
end;

procedure TfrmMain.UpdateSelInfo;
begin
  if FHasSel then
  begin
    lblSel.Caption := Format(
      'Start: %.3f s     End: %.3f s     Length: %.3f s     (right-click to clear)',
      [FSelStart, FSelEnd, FSelEnd - FSelStart]);
    lblFxInfo.Caption := Format('Target: selection %.3f - %.3f s',
      [FSelStart, FSelEnd]);
  end
  else
  begin
    lblSel.Caption := 'Start / End: drag on the waveform to select a region';
    if FPeakCount > 0 then
      lblFxInfo.Caption := Format('Target: whole sound (0 - %.3f s)', [FDur])
    else
      lblFxInfo.Caption := 'Target: whole sound';
  end;
end;

function TfrmMain.DispDur: Double;
begin
  // duration of what the waveform box currently shows
  if FTempOn then
    Result := FTmpDur
  else
    Result := FDur;
end;

function TfrmMain.PixelToTime(X: Integer): Double;
var
  D: Double;
begin
  D := DispDur;
  if (pbWave.Width < 2) or (D <= 0) then
  begin
    Result := 0;
    Exit;
  end;
  Result := X / (pbWave.Width - 1) * D;
  if Result < 0 then Result := 0;
  if Result > FDur then Result := FDur;     // selection stays inside the sound
end;

procedure TfrmMain.pbWaveMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if FPeakCount = 0 then
    Exit;
  if Button = mbRight then
  begin
    if FHasSel then
    begin
      ClearSelection;
      InvalidateTemp;
      pbWave.Invalidate;
    end;
    Exit;
  end;
  if Button <> mbLeft then
    Exit;
  FDragging := True;
  FDragMoved := False;
  FAnchorX := X;
  FAnchorT := PixelToTime(X);
end;

procedure TfrmMain.pbWaveMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  T: Double;
begin
  if not FDragging then
    Exit;
  if (not FDragMoved) and (Abs(X - FAnchorX) < 3) then
    Exit;
  if not FDragMoved then
  begin
    FDragMoved := True;
    InvalidateTemp;        // changing the region makes a temporary FX obsolete
  end;
  T := PixelToTime(X);
  if T < FAnchorT then
  begin
    FSelStart := T;
    FSelEnd := FAnchorT;
  end
  else
  begin
    FSelStart := FAnchorT;
    FSelEnd := T;
  end;
  FHasSel := FSelEnd - FSelStart > 0.0005;
  UpdateSelInfo;           // Start / End are shown live while dragging
  pbWave.Invalidate;
end;

procedure TfrmMain.pbWaveMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if not FDragging then
    Exit;
  FDragging := False;
  if (not FDragMoved) and FHasSel then
  begin
    // a plain click (no drag) clears the selection
    ClearSelection;
    InvalidateTemp;
    pbWave.Invalidate;
  end;
end;

procedure TfrmMain.pbWavePaint(Sender: TObject);
const
  TimeSteps: array[0..12] of Double =
    (0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50, 100);
var
  Bmp: TBitmap;
  Cnv: TCanvas;
  PLo, PHi: TPeakArray;
  PCnt: Integer;
  PDur, PVal: Double;
  LineClr: TColor;
  W, H, Mid, HalfH, X, Y, I, K, B, B1, B2, Lo, Hi, Y1, Y2: Integer;
  SX1, SX2, LX, LX2, LY, TW, TW2: Integer;
  Step: Double;
  Msg, Info, ST, ET: string;
begin
  W := pbWave.Width;
  H := pbWave.Height;
  if (W < 2) or (H < 2) then
    Exit;
  Mid := H div 2;
  HalfH := Mid - 2;

  // what is shown: the temporary effect preview (orange) or the sound itself
  if FTempOn then
  begin
    PLo := FTmpLo;
    PHi := FTmpHi;
    PCnt := FTmpCount;
    PDur := FTmpDur;
    PVal := FTmpPeak;
    LineClr := clWaveFx;
  end
  else
  begin
    PLo := FPeakLo;
    PHi := FPeakHi;
    PCnt := FPeakCount;
    PDur := FDur;
    PVal := FPeakVal;
    LineClr := clWaveLine;
  end;

  // draw off-screen, then copy: no flicker while the selection is dragged
  Bmp := TBitmap.Create;
  try
    Bmp.Width := W;
    Bmp.Height := H;
    Cnv := Bmp.Canvas;

    Cnv.Brush.Style := bsSolid;
    Cnv.Brush.Color := clWaveBg;
    Cnv.FillRect(Rect(0, 0, W, H));
    Cnv.Font.Name := 'Tahoma';
    Cnv.Font.Size := 7;
    Cnv.Font.Color := clWaveText;
    Cnv.Pen.Style := psSolid;
    Cnv.Pen.Width := 1;

    if (PCnt = 0) or (PDur <= 0) then
    begin
      // nothing generated yet
      Cnv.Pen.Color := clWaveAxis;
      Cnv.MoveTo(0, Mid);
      Cnv.LineTo(W, Mid);
      Msg := 'Waveform preview - click a preset, or press Generate / Preview';
      Cnv.Brush.Style := bsClear;
      Cnv.TextOut((W - Cnv.TextWidth(Msg)) div 2,
        Mid - Cnv.TextHeight(Msg) - 2, Msg);
    end
    else
    begin
      // selected region (Start..End) gets a lighter background
      SX1 := 0;
      SX2 := 0;
      if FHasSel then
      begin
        SX1 := Round(FSelStart / PDur * (W - 1));
        SX2 := Round(FSelEnd / PDur * (W - 1));
        if SX1 < 0 then SX1 := 0;
        if SX2 > W - 1 then SX2 := W - 1;
        Cnv.Brush.Style := bsSolid;
        Cnv.Brush.Color := clWaveSel;
        Cnv.FillRect(Rect(SX1, 0, SX2 + 1, H));
      end;

      // time grid: pick a step that leaves roughly 70 px or more between lines
      Step := TimeSteps[High(TimeSteps)];
      for I := Low(TimeSteps) to High(TimeSteps) do
        if TimeSteps[I] * W / PDur >= 70 then
        begin
          Step := TimeSteps[I];
          Break;
        end;
      Cnv.Brush.Style := bsClear;
      K := 0;
      while K * Step <= PDur + 1E-9 do
      begin
        X := Round(K * Step / PDur * (W - 1));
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
        B1 := X * PCnt div W;
        B2 := (X + 1) * PCnt div W - 1;
        if B2 < B1 then B2 := B1;
        if B2 >= PCnt then B2 := PCnt - 1;
        Lo := 32767;
        Hi := -32768;
        for B := B1 to B2 do
        begin
          if PLo[B] < Lo then Lo := PLo[B];
          if PHi[B] > Hi then Hi := PHi[B];
        end;
        Y1 := Mid - Round(Hi / 32767 * HalfH);
        Y2 := Mid - Round(Lo / 32767 * HalfH);
        if (Hi >= 32767) or (Lo <= -32767) then
          Cnv.Pen.Color := clRed            // clipped
        else
          Cnv.Pen.Color := LineClr;
        Cnv.MoveTo(X, Y1);
        Cnv.LineTo(X, Y2 + 1);
      end;

      // Start / End markers with their times
      if FHasSel then
      begin
        Cnv.Pen.Color := clWaveMark;
        Cnv.MoveTo(SX1, 0);
        Cnv.LineTo(SX1, H);
        Cnv.MoveTo(SX2, 0);
        Cnv.LineTo(SX2, H);
        Cnv.Brush.Style := bsClear;
        Cnv.Font.Color := clWaveMark;
        ST := Format('S %.3fs', [FSelStart]);
        ET := Format('E %.3fs', [FSelEnd]);
        TW := Cnv.TextWidth(ST);
        TW2 := Cnv.TextWidth(ET);
        LX := SX1 + 3;
        if LX + TW > W - 2 then LX := W - 2 - TW;
        Cnv.TextOut(LX, 14, ST);
        LX2 := SX2 + 3;
        if LX2 + TW2 > W - 2 then LX2 := SX2 - 3 - TW2;
        LY := 14;
        if (LX2 < LX + TW + 4) and (LX2 + TW2 + 4 > LX) then
          LY := 26;                         // labels would overlap: next row
        Cnv.TextOut(LX2, LY, ET);
        Cnv.Font.Color := clWaveText;
      end;

      // real-time play position
      if FPlaying and (FPlayDur > 0) then
      begin
        LX := Round(FPlayPos / FPlayDur * (W - 1));
        if LX < 0 then LX := 0;
        if LX > W - 1 then LX := W - 1;
        Cnv.Pen.Color := clWavePos;
        Cnv.MoveTo(LX, 0);
        Cnv.LineTo(LX, H);
        ST := Format('%.3fs', [FPlayPos]);
        TW := Cnv.TextWidth(ST);
        Cnv.Brush.Style := bsClear;
        Cnv.Font.Color := clWavePos;
        if LX + 4 + TW > W - 2 then
          Cnv.TextOut(LX - 4 - TW, H - Cnv.TextHeight('0') - 14, ST)
        else
          Cnv.TextOut(LX + 4, H - Cnv.TextHeight('0') - 14, ST);
        Cnv.Font.Color := clWaveText;
      end;

      // info line (top right)
      if FChannels = 2 then Info := 'stereo' else Info := 'mono';
      Info := Format('%.2f s   %d Hz   %s   peak %.3f',
        [PDur, FRate, Info, PVal]);
      if FTempOn then
        Info := 'FX PREVIEW (temporary)   ' + Info
      else if FFxApplied then
        Info := 'FX applied   ' + Info;
      Cnv.Brush.Style := bsClear;
      Cnv.TextOut(W - Cnv.TextWidth(Info) - 6, 2, Info);
    end;

    // frame
    Cnv.Brush.Style := bsClear;
    Cnv.Pen.Color := clWaveAxis;
    Cnv.Rectangle(0, 0, W, H);

    pbWave.Canvas.Draw(0, 0, Bmp);
  finally
    Bmp.Free;
  end;
end;

{ effects }

function TfrmMain.ReadFxParams(out P: TFxParams): Boolean;
var
  DT, DF, DM, RR, RD, RM: Double;
begin
  Result := False;
  if not (ParseFloat(edtDelayTime.Text, DT) and ParseFloat(edtDelayFb.Text, DF) and
    ParseFloat(edtDelayMix.Text, DM) and ParseFloat(edtRevRoom.Text, RR) and
    ParseFloat(edtRevDamp.Text, RD) and ParseFloat(edtRevMix.Text, RM)) then
  begin
    ShowMessage('Effect settings must be numbers.');
    Exit;
  end;
  if (DT < 1) or (DT > 2000) then
  begin
    ShowMessage('Delay time must be between 1 and 2000 ms.');
    Exit;
  end;
  if (DF < 0) or (DF > 95) then
  begin
    ShowMessage('Delay feedback must be between 0 and 95 %.');
    Exit;
  end;
  if (DM < 0) or (DM > 100) then
  begin
    ShowMessage('Delay mix must be between 0 and 100 %.');
    Exit;
  end;
  if (RR < 0) or (RR > 100) then
  begin
    ShowMessage('Reverb room size must be between 0 and 100 %.');
    Exit;
  end;
  if (RD < 0) or (RD > 100) then
  begin
    ShowMessage('Reverb damping must be between 0 and 100 %.');
    Exit;
  end;
  if (RM < 0) or (RM > 100) then
  begin
    ShowMessage('Reverb mix must be between 0 and 100 %.');
    Exit;
  end;
  P.DelayOn := chkDelay.Checked;
  P.DelayMs := DT;
  P.DelayFeedback := DF / 100;
  P.DelayMix := DM / 100;
  P.ReverbOn := chkReverb.Checked;
  P.ReverbRoom := RR / 100;
  P.ReverbDamp := RD / 100;
  P.ReverbMix := RM / 100;
  Result := True;
end;

procedure TfrmMain.GetTargetRange(out S, E: Integer);
var
  Frames: Integer;
begin
  // frames the effect works on: the selection, or the whole sound
  Frames := Length(FSamples) div FChannels;
  S := 0;
  E := Frames;
  if FHasSel then
  begin
    S := Round(FSelStart * FRate);
    E := Round(FSelEnd * FRate);
    if S < 0 then S := 0;
    if E > Frames then E := Frames;
    if E - S < 1 then
    begin
      S := 0;
      E := Frames;
    end;
  end;
end;

procedure TfrmMain.btnFxDefaultClick(Sender: TObject);
begin
  SetFxDefaults;
  InvalidateTemp;
  lblStatus.Caption := 'Effect settings reset to default';
end;

procedure TfrmMain.btnFxPreviewClick(Sender: TObject);
var
  P: TFxParams;
  S, E: Integer;
  PeakOut: Double;
  Ok: Boolean;
begin
  if not ReadFxParams(P) then
    Exit;
  if not (P.DelayOn or P.ReverbOn) then
  begin
    ShowMessage('Tick Delay and/or Reverb first.');
    Exit;
  end;
  if not EnsureSound then
    Exit;
  InvalidateTemp;                 // drop an older preview
  GetTargetRange(S, E);
  StopPlay;
  Screen.Cursor := crHourGlass;
  try
    Ok := RenderFx(FSamples, FChannels, FRate, S, E, P, FTemp, PeakOut);
  finally
    Screen.Cursor := crDefault;
  end;
  if not Ok then
  begin
    lblStatus.Caption := 'Nothing to process (empty selection?)';
    Exit;
  end;

  FTmpPeak := PeakOut;
  FTmpDur := (Length(FTemp) div FChannels) / FRate;
  BuildPeaks(FTemp, FTmpLo, FTmpHi, FTmpCount);
  FTempOn := True;
  btnFxApply.Enabled := True;
  pbWave.Invalidate;

  StartPlay(FTemp);
  lblStatus.Caption := Format(
    'FX preview (temporary): %.3f s, peak %.3f  -  press Apply Effect to keep it',
    [FTmpDur, FTmpPeak]);
end;

procedure TfrmMain.btnFxApplyClick(Sender: TObject);
begin
  if (not FTempOn) or (Length(FTemp) = 0) then
  begin
    ShowMessage('Press Preview FX first, then Apply Effect.');
    Exit;
  end;
  StopPlay;
  FSamples := FTemp;              // the previewed result becomes the sound
  SetLength(FTemp, 0);
  FPeakVal := FTmpPeak;
  FDur := (Length(FSamples) div FChannels) / FRate;
  BuildPeaks(FSamples, FPeakLo, FPeakHi, FPeakCount);
  FFxApplied := True;
  FTempOn := False;
  SetLength(FTmpLo, 0);
  SetLength(FTmpHi, 0);
  FTmpCount := 0;
  btnFxApply.Enabled := False;
  UpdateSelInfo;
  pbWave.Invalidate;
  lblStatus.Caption := Format(
    'Effect applied: %.3f s, peak %.3f  -  Export WAV saves this version, Generate restores the original',
    [FDur, FPeakVal]);
end;

{ buttons }

procedure TfrmMain.btnGenerateClick(Sender: TObject);
begin
  Generate(False);                // fresh sound from the expression (drops FX)
end;

procedure TfrmMain.btnPreviewClick(Sender: TObject);
begin
  if not EnsureSound then
    Exit;
  // async + memory: FWav must not be freed/changed while playing
  StartPlay(FSamples);
end;

procedure TfrmMain.btnStopClick(Sender: TObject);
begin
  StopPlay;
end;

procedure TfrmMain.btnExportClick(Sender: TObject);
var
  FS: TFileStream;
begin
  if not EnsureSound then
    Exit;
  if dlgSave.Execute then
  begin
    FS := TFileStream.Create(dlgSave.FileName, fmCreate);
    try
      WriteWav(FS, FSamples);
    finally
      FS.Free;
    end;
    lblStatus.Caption := 'Saved: ' + dlgSave.FileName;
  end;
end;

procedure TfrmMain.WriteWav(S: TStream; const Smp: TSampleArray);
var
  H: TWavHeader;
  DataBytes: Cardinal;
begin
  DataBytes := Cardinal(Length(Smp)) * SizeOf(SmallInt);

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
  S.WriteBuffer(Smp[0], DataBytes);
end;

procedure TfrmMain.btnReverseClick(Sender: TObject);
var
  S, E, A, B, C: Integer;
  Tmp: SmallInt;
begin
  if not EnsureSound then
    Exit;
  StopPlay;
  InvalidateTemp;                 // a temporary FX preview would be stale
  GetTargetRange(S, E);           // the selection, or the whole sound
  // swap frame S+k with frame E-1-k (all channels together)
  A := S;
  B := E - 1;
  while A < B do
  begin
    for C := 0 to FChannels - 1 do
    begin
      Tmp := FSamples[A * FChannels + C];
      FSamples[A * FChannels + C] := FSamples[B * FChannels + C];
      FSamples[B * FChannels + C] := Tmp;
    end;
    Inc(A);
    Dec(B);
  end;
  BuildPeaks(FSamples, FPeakLo, FPeakHi, FPeakCount);
  pbWave.Invalidate;
  if FHasSel then
    lblStatus.Caption := Format('Reversed selection %.3f - %.3f s  -  press Reverse again to undo',
      [FSelStart, FSelEnd])
  else
    lblStatus.Caption := 'Reversed the whole sound  -  press Reverse again to undo, Generate restores the original';
end;

procedure TfrmMain.btnClearClick(Sender: TObject);
begin
   memoExpr.Clear;
end;

end.
