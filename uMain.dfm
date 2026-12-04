object frmMain: TfrmMain
  Left = 228
  Top = 122
  BorderIcons = [biSystemMenu, biMinimize]
  BorderStyle = bsSingle
  Caption = 'Simple Wave Generator v1.6'
  ClientHeight = 568
  ClientWidth = 903
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Position = poDesktopCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  DesignSize = (
    903
    568)
  PixelsPerInch = 96
  TextHeight = 13
  object lblPresets: TLabel
    Left = 12
    Top = 10
    Width = 66
    Height = 13
    Caption = 'Presets (click)'
  end
  object lblExpr: TLabel
    Left = 220
    Top = 10
    Width = 323
    Height = 13
    Caption = 
      'Expression  (t = time, n = sample, N = total, T = 1/rate, pi, x,' +
      ' y, f)'
  end
  object lblDuration: TLabel
    Left = 12
    Top = 366
    Width = 57
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Duration (s)'
  end
  object lblRate: TLabel
    Left = 118
    Top = 366
    Width = 57
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Sample rate'
  end
  object lblX: TLabel
    Left = 320
    Top = 366
    Width = 6
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'x'
  end
  object lblY: TLabel
    Left = 400
    Top = 366
    Width = 6
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'y'
  end
  object lblF: TLabel
    Left = 480
    Top = 366
    Width = 4
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'f'
  end
  object lblStatus: TLabel
    Left = 12
    Top = 550
    Width = 31
    Height = 13
    Anchors = [akLeft, akRight, akBottom]
    Caption = 'Ready'
  end
  object Label1: TLabel
    Left = 802
    Top = 550
    Width = 89
    Height = 13
    Anchors = [akRight, akBottom]
    Caption = 'Atjek Project 2026'
  end
  object lblWave: TLabel
    Left = 12
    Top = 222
    Width = 50
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Waveform'
  end
  object lblSel: TLabel
    Left = 100
    Top = 222
    Width = 252
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Start / End: drag on the waveform to select a region'
  end
  object pbWave: TPaintBox
    Left = 12
    Top = 238
    Width = 879
    Height = 120
    Cursor = crCross
    Anchors = [akLeft, akRight, akBottom]
    OnMouseDown = pbWaveMouseDown
    OnMouseMove = pbWaveMouseMove
    OnMouseUp = pbWaveMouseUp
    OnPaint = pbWavePaint
  end
  object lbPresets: TListBox
    Left = 12
    Top = 30
    Width = 197
    Height = 128
    Anchors = [akLeft, akTop, akBottom]
    ItemHeight = 13
    TabOrder = 0
    OnClick = lbPresetsClick
  end
  object btnPresetSave: TButton
    Left = 12
    Top = 162
    Width = 96
    Height = 24
    Anchors = [akLeft, akBottom]
    Caption = 'Save Preset'
    TabOrder = 1
    OnClick = btnPresetSaveClick
  end
  object btnPresetDelete: TButton
    Left = 113
    Top = 162
    Width = 96
    Height = 24
    Anchors = [akLeft, akBottom]
    Caption = 'Delete'
    TabOrder = 2
    OnClick = btnPresetDeleteClick
  end
  object btnPresetLoad: TButton
    Left = 12
    Top = 190
    Width = 96
    Height = 24
    Anchors = [akLeft, akBottom]
    Caption = 'Load JSON...'
    TabOrder = 3
    OnClick = btnPresetLoadClick
  end
  object btnPresetExport: TButton
    Left = 113
    Top = 190
    Width = 96
    Height = 24
    Anchors = [akLeft, akBottom]
    Caption = 'Save JSON...'
    TabOrder = 4
    OnClick = btnPresetExportClick
  end
  object memoExpr: TMemo
    Left = 216
    Top = 30
    Width = 675
    Height = 184
    Anchors = [akLeft, akTop, akRight, akBottom]
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Courier New'
    Font.Style = []
    ParentFont = False
    ScrollBars = ssVertical
    TabOrder = 5
    OnChange = GenInputChange
    OnKeyDown = memoExprKeyDown
  end
  object edtDuration: TEdit
    Left = 12
    Top = 384
    Width = 90
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 6
    OnChange = GenInputChange
  end
  object edtRate: TEdit
    Left = 118
    Top = 384
    Width = 90
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 7
    OnChange = GenInputChange
  end
  object chkStereo: TCheckBox
    Left = 224
    Top = 386
    Width = 70
    Height = 17
    Anchors = [akLeft, akBottom]
    Caption = 'Stereo'
    Checked = True
    State = cbChecked
    TabOrder = 8
    OnClick = GenInputChange
  end
  object edtX: TEdit
    Left = 320
    Top = 384
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 9
    OnChange = GenInputChange
  end
  object edtY: TEdit
    Left = 400
    Top = 384
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 10
    OnChange = GenInputChange
  end
  object edtF: TEdit
    Left = 480
    Top = 384
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 11
    OnChange = GenInputChange
  end
  object gbFx: TGroupBox
    Left = 12
    Top = 414
    Width = 879
    Height = 84
    Anchors = [akLeft, akRight, akBottom]
    Caption = ' Effects '
    TabOrder = 12
    object lblDelayTime: TLabel
      Left = 88
      Top = 22
      Width = 46
      Height = 13
      Caption = 'Time (ms)'
    end
    object lblDelayFb: TLabel
      Left = 212
      Top = 22
      Width = 60
      Height = 13
      Caption = 'Feedback %'
    end
    object lblDelayMix: TLabel
      Left = 346
      Top = 22
      Width = 30
      Height = 13
      Caption = 'Mix %'
    end
    object lblRevRoom: TLabel
      Left = 88
      Top = 52
      Width = 41
      Height = 13
      Caption = 'Room %'
    end
    object lblRevDamp: TLabel
      Left = 212
      Top = 52
      Width = 55
      Height = 13
      Caption = 'Damping %'
    end
    object lblRevMix: TLabel
      Left = 346
      Top = 52
      Width = 30
      Height = 13
      Caption = 'Mix %'
    end
    object lblFxInfo: TLabel
      Left = 470
      Top = 56
      Width = 99
      Height = 13
      Caption = 'Target: whole sound'
    end
    object chkDelay: TCheckBox
      Left = 10
      Top = 20
      Width = 70
      Height = 17
      Caption = 'Delay'
      Checked = True
      State = cbChecked
      TabOrder = 0
      OnClick = FxParamChange
    end
    object edtDelayTime: TEdit
      Left = 144
      Top = 18
      Width = 56
      Height = 21
      TabOrder = 1
      OnChange = FxParamChange
    end
    object edtDelayFb: TEdit
      Left = 278
      Top = 18
      Width = 56
      Height = 21
      TabOrder = 2
      OnChange = FxParamChange
    end
    object edtDelayMix: TEdit
      Left = 384
      Top = 18
      Width = 56
      Height = 21
      TabOrder = 3
      OnChange = FxParamChange
    end
    object chkReverb: TCheckBox
      Left = 10
      Top = 50
      Width = 70
      Height = 17
      Caption = 'Reverb'
      Checked = True
      State = cbChecked
      TabOrder = 4
      OnClick = FxParamChange
    end
    object edtRevRoom: TEdit
      Left = 144
      Top = 48
      Width = 56
      Height = 21
      TabOrder = 5
      OnChange = FxParamChange
    end
    object edtRevDamp: TEdit
      Left = 278
      Top = 48
      Width = 56
      Height = 21
      TabOrder = 6
      OnChange = FxParamChange
    end
    object edtRevMix: TEdit
      Left = 384
      Top = 48
      Width = 56
      Height = 21
      TabOrder = 7
      OnChange = FxParamChange
    end
    object btnFxPreview: TButton
      Left = 470
      Top = 18
      Width = 120
      Height = 28
      Caption = 'Preview FX'
      TabOrder = 8
      OnClick = btnFxPreviewClick
    end
    object btnFxApply: TButton
      Left = 600
      Top = 18
      Width = 120
      Height = 28
      Caption = 'Apply Effect'
      Enabled = False
      TabOrder = 9
      OnClick = btnFxApplyClick
    end
    object btnFxDefault: TButton
      Left = 730
      Top = 18
      Width = 120
      Height = 28
      Caption = 'Default'
      TabOrder = 10
      OnClick = btnFxDefaultClick
    end
  end
  object btnGenerate: TButton
    Left = 12
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Generate'
    TabOrder = 13
    OnClick = btnGenerateClick
  end
  object btnPreview: TButton
    Left = 252
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Preview'
    TabOrder = 14
    OnClick = btnPreviewClick
  end
  object btnStop: TButton
    Left = 372
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Stop'
    TabOrder = 15
    OnClick = btnStopClick
  end
  object btnExport: TButton
    Left = 780
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Export WAV'
    TabOrder = 16
    OnClick = btnExportClick
  end
  object btnClear: TButton
    Left = 492
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Clear'
    TabOrder = 17
    OnClick = btnClearClick
  end
  object btnReverse: TButton
    Left = 132
    Top = 506
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Reverse'
    TabOrder = 18
    OnClick = btnReverseClick
  end
  object dlgSave: TSaveDialog
    DefaultExt = 'wav'
    Filter = 'WAV file (*.wav)|*.wav'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 640
    Top = 610
  end
  object dlgJsonSave: TSaveDialog
    DefaultExt = 'json'
    Filter = 'JSON presets (*.json)|*.json|All files (*.*)|*.*'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 672
    Top = 610
  end
  object dlgJsonOpen: TOpenDialog
    DefaultExt = 'json'
    Filter = 'JSON presets (*.json)|*.json|All files (*.*)|*.*'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Left = 704
    Top = 610
  end
end
