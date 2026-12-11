Imports Forms
Imports Collections
Imports mod_editors

Namespace mod_editors_combo

   Class TComboEditor
      Inherits TLabeledEditor<HComboBox>

      Sub New(pParent As TWinControl, pCaption As String, pProps As TEditorProps = NULL)
         MyBase.New(pParent, pCaption, pProps)
      End Sub

      Property ListaOpcoes As String
         Get
            ListaOpcoes = me.Control.ListaOpcoes
         End Get
         Set(pValue As String)
            me._setListaOpcoes(pValue)
         End Set
      End Property

      Private Sub _setListaOpcoes(pValue As String)
         me.Control.ListaOpcoes = me._normalizeListaOpcoes(pValue)
      End Sub

      Private Function _normalizeListaOpcoes(pValue As String) As String
         Dim raw As String = Trim(pValue)
         If raw = "" Then
            _normalizeListaOpcoes = ""
            Exit Function
         End If

         Dim quoteChar As String = Chr(34)
         Dim result As String = ""
         Dim current As String = ""
         Dim ch As String = ""
         Dim entry As String = ""
         Dim inQuotes As Boolean = False
         Dim totalLen As Integer = Len(raw)
         Dim idx As Integer = 1

         While idx <= totalLen
            ch = Mid(raw, idx, 1)
            If ch = quoteChar Then
               inQuotes = Not inQuotes
               current = current & ch
            ElseIf ch = ";" And Not inQuotes Then
               entry = Trim(current)
               If entry <> "" Then
                  If Not (Len(entry) >= 2 And Mid(entry, 1, 1) = quoteChar And Mid(entry, Len(entry), 1) = quoteChar) Then
                     entry = quoteChar & entry & quoteChar
                  End If
                  If result <> "" Then
                     result = result & ";"
                  End If
                  result = result & entry
               End If
               current = ""
            Else
               current = current & ch
            End If
            idx = idx + 1
         End While

         entry = Trim(current)
         If entry <> "" Then
            If Not (Len(entry) >= 2 And Mid(entry, 1, 1) = quoteChar And Mid(entry, Len(entry), 1) = quoteChar) Then
               entry = quoteChar & entry & quoteChar
            End If
            If result <> "" Then
               result = result & ";"
            End If
            result = result & entry
         End If

         _normalizeListaOpcoes = result
      End Function

      Property ValueList As TStringList
         Get
            ValueList = me.Control.ValueList
         End Get
         Set(pValue As TStringList)
            me._setValueList(pValue)
         End Set
      End Property

      Private Sub _setValueList(pValue As TStringList)
         me.Control.ValueList.Text = pValue.Text
      End Sub

      Property ValueSelect As String
         Get
            ValueSelect = me.Control.ValueSelect
         End Get
         Set(pValue As String)
            me._setValueSelect(pValue)
         End Set
      End Property

      Private Sub _setValueSelect(pValue As String)
         me.Control.ValueSelect = pValue
      End Sub

      Property SelectedItem As Integer
         Get
            SelectedItem = me.Control.SelectedItem
         End Get
         Set(pValue As Integer)
            me._setSelectedItem(pValue)
         End Set
      End Property

      Private Sub _setSelectedItem(pValue As Integer)
         me.Control.SelectedItem = pValue
      End Sub

      Property ItemIndex As Integer
         Get
            ItemIndex = me.Control.ItemIndex
         End Get
         Set(pValue As Integer)
            me._setItemIndex(pValue)
         End Set
      End Property

      Private Sub _setItemIndex(pValue As Integer)
         me.Control.ItemIndex = pValue
      End Sub

      Property Items As TStrings
         Get
            Items = me.Control.Items
         End Get
         Set(pValue As TStrings)
            me._setItems(pValue)
         End Set
      End Property

      Private Sub _setItems(pValue As TStrings)
         me.Control.Items = pValue
      End Sub

      Property NameSelect As String
         Get
            If me.Control.Items <> NULL Then
               If me.Control.Items.Count > 0 And me.Control.SelectedItem >= 0 And me.Control.SelectedItem < me.Control.Items.Count Then
                  NameSelect = me.Control.Items.Strings(me.Control.SelectedItem)
               End If
            End If
         End Get
      End Property

      Protected Overrides Function GetText() As String
         GetText = me.Control.ValueSelect
      End Function

      Protected Overrides Sub SetText(pValue As String)
         me.Control.ValueSelect = pValue
      End Sub

      Protected Overrides Sub OnApply(pProps As TEditorProps)
         If pProps.ListaOpcoes <> "" Then
            me.ListaOpcoes = pProps.ListaOpcoes
         End If
      End Sub

      Overrides Sub SetFocus()
         me.Control.SetFocus()
      End Sub

      Overrides Sub Free()
         MyBase.Free()
      End Sub
   End Class

End Namespace
