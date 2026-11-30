object frmMain: TfrmMain
  Left = 209
  Top = 152
  Width = 911
  Height = 605
  BorderIcons = [biSystemMenu, biMinimize]
  Caption = 'Simple Wave Generator v1.4'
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
    574)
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
    Left = 172
    Top = 10
    Width = 323
    Height = 13
    Caption = 
      'Expression  (t = time, n = sample, N = total, T = 1/rate, pi, x,' +
      ' y, f)'
  end
  object lblDuration: TLabel
    Left = 12
    Top = 450
    Width = 57
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Duration (s)'
  end
  object lblRate: TLabel
    Left = 118
    Top = 450
    Width = 57
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Sample rate'
  end
  object lblX: TLabel
    Left = 320
    Top = 450
    Width = 6
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'x'
  end
  object lblY: TLabel
    Left = 400
    Top = 450
    Width = 6
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'y'
  end
  object lblF: TLabel
    Left = 480
    Top = 450
    Width = 4
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'f'
  end
  object lblStatus: TLabel
    Left = 12
    Top = 546
    Width = 31
    Height = 13
    Anchors = [akLeft, akRight, akBottom]
    Caption = 'Ready'
  end
  object Label1: TLabel
    Left = 802
    Top = 546
    Width = 89
    Height = 13
    Caption = 'Atjek Project 2026'
  end
  object lblWave: TLabel
    Left = 12
    Top = 314
    Width = 47
    Height = 13
    Anchors = [akLeft, akBottom]
    Caption = 'Waveform'
  end
  object pbWave: TPaintBox
    Left = 12
    Top = 330
    Width = 879
    Height = 110
    Anchors = [akLeft, akRight, akBottom]
    OnPaint = pbWavePaint
  end
  object lbPresets: TListBox
    Left = 12
    Top = 30
    Width = 197
    Height = 276
    Anchors = [akLeft, akTop, akBottom]
    ItemHeight = 13
    TabOrder = 0
    OnClick = lbPresetsClick
  end
  object memoExpr: TMemo
    Left = 216
    Top = 30
    Width = 675
    Height = 276
    Anchors = [akLeft, akTop, akRight, akBottom]
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Courier New'
    Font.Style = []
    ParentFont = False
    ScrollBars = ssVertical
    TabOrder = 1
    OnKeyDown = memoExprKeyDown
  end
  object edtDuration: TEdit
    Left = 12
    Top = 468
    Width = 90
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 2
  end
  object edtRate: TEdit
    Left = 118
    Top = 468
    Width = 90
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 3
  end
  object chkStereo: TCheckBox
    Left = 224
    Top = 470
    Width = 70
    Height = 17
    Anchors = [akLeft, akBottom]
    Caption = 'Stereo'
    Checked = True
    State = cbChecked
    TabOrder = 4
  end
  object edtX: TEdit
    Left = 320
    Top = 468
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 5
  end
  object edtY: TEdit
    Left = 400
    Top = 468
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 6
  end
  object edtF: TEdit
    Left = 480
    Top = 468
    Width = 70
    Height = 21
    Anchors = [akLeft, akBottom]
    TabOrder = 7
  end
  object btnPreview: TButton
    Left = 12
    Top = 504
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Preview'
    TabOrder = 8
    OnClick = btnPreviewClick
  end
  object btnStop: TButton
    Left = 132
    Top = 504
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Stop'
    TabOrder = 9
    OnClick = btnStopClick
  end
  object btnExport: TButton
    Left = 252
    Top = 504
    Width = 110
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = 'Export WAV'
    TabOrder = 10
    OnClick = btnExportClick
  end
  object btnClear: TButton
    Left = 376
    Top = 504
    Width = 110
    Height = 30
    Caption = 'Clear'
    TabOrder = 11
    OnClick = btnClearClick
  end
  object dlgSave: TSaveDialog
    DefaultExt = 'wav'
    Filter = 'WAV file (*.wav)|*.wav'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 600
    Top = 506
  end
end
