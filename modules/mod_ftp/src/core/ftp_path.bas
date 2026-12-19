Imports Collections
Imports mod_tobject

' Remote path helpers. Remote paths always use "/" as separator.
Namespace ftp_path

   Class FtpPath
      Inherits TTObject

      Shared Function Separator() As String
         Separator = "/"
      End Function

      Shared Function ReplaceAll(pText As String, pFind As String, pWith As String) As String
         Dim result As String = ""
         Dim rest As String = pText
         Dim found As Integer = InStr(rest, pFind)
         If pFind = "" Then
            ReplaceAll = pText
            Exit Function
         End If
         While found > 0
            result = result & Left(rest, found - 1) & pWith
            rest = Mid(rest, found + Len(pFind))
            found = InStr(rest, pFind)
         End While
         ReplaceAll = result & rest
      End Function

      ' Trims, converts "\" to "/", collapses "//" and drops the trailing "/" (except root).
      Shared Function Normalize(pPath As String) As String
         Dim result As String = FtpPath.ReplaceAll(Trim(pPath), "\", "/")
         While InStr(result, "//") > 0
            result = FtpPath.ReplaceAll(result, "//", "/")
         End While
         While (Len(result) > 1) And (Right(result, 1) = "/")
            result = Left(result, Len(result) - 1)
         End While
         Normalize = result
      End Function

      Shared Function IsRoot(pPath As String) As Boolean
         IsRoot = (FtpPath.Normalize(pPath) = "/")
      End Function

      Shared Function IsAbsolute(pPath As String) As Boolean
         IsAbsolute = (Left(FtpPath.Normalize(pPath), 1) = "/")
      End Function

      Shared Function Combine(pBase As String, pName As String) As String
         Dim base As String = FtpPath.Normalize(pBase)
         Dim name As String = FtpPath.Normalize(pName)
         If name = "" Then
            Combine = base
            Exit Function
         End If
         If (Left(name, 1) = "/") Or (base = "") Then
            Combine = name
            Exit Function
         End If
         If base = "/" Then
            Combine = "/" & name
            Exit Function
         End If
         Combine = base & "/" & name
      End Function

      Shared Function LastSeparator(pPath As String) As Integer
         Dim i As Integer = Len(pPath)
         While i > 0
            If Mid(pPath, i, 1) = "/" Then
               LastSeparator = i
               Exit Function
            End If
            i = i - 1
         End While
         LastSeparator = 0
      End Function

      ' "" for a relative single name, "/" for a root child.
      Shared Function ParentOf(pPath As String) As String
         Dim path As String = FtpPath.Normalize(pPath)
         Dim idx As Integer = FtpPath.LastSeparator(path)
         If (path = "/") Or (idx = 0) Then
            ParentOf = ""
            Exit Function
         End If
         If idx = 1 Then
            ParentOf = "/"
            Exit Function
         End If
         ParentOf = Left(path, idx - 1)
      End Function

      Shared Function NameOf(pPath As String) As String
         Dim path As String = FtpPath.Normalize(pPath)
         Dim idx As Integer = FtpPath.LastSeparator(path)
         If path = "/" Then
            NameOf = ""
            Exit Function
         End If
         NameOf = Mid(path, idx + 1)
      End Function

      ' Non-empty path parts; the consumer owns the list.
      Shared Function Segments(pPath As String) As StringList
         Dim parts As New StringList()
         Dim rest As String = FtpPath.Normalize(pPath)
         Dim found As Integer = 0
         Dim piece As String = ""
         While rest <> ""
            found = InStr(rest, "/")
            If found = 0 Then
               piece = rest
               rest = ""
            Else
               piece = Left(rest, found - 1)
               rest = Mid(rest, found + 1)
            End If
            If piece <> "" Then
               parts.Add(piece)
            End If
         End While
         Segments = parts
      End Function

      ' Converts a local relative path ("a\b.txt") into a remote one ("a/b.txt").
      Shared Function FromLocalRelative(pRelative As String) As String
         FromLocalRelative = FtpPath.Normalize(FtpPath.ReplaceAll(pRelative, "\", "/"))
      End Function

      ' Converts a remote relative path ("a/b.txt") into a local one ("a\b.txt").
      Shared Function ToLocalRelative(pRelative As String) As String
         ToLocalRelative = FtpPath.ReplaceAll(FtpPath.Normalize(pRelative), "/", "\")
      End Function

      ' pFull relative to pBase ("a/b.txt"); "" when pFull is not under pBase.
      Shared Function RelativeTo(pBase As String, pFull As String) As String
         Dim baseText As String = FtpPath.Normalize(pBase)
         Dim fullText As String = FtpPath.Normalize(pFull)
         If baseText <> "/" Then
            baseText = baseText & "/"
         End If
         If LCase(Left(fullText, Len(baseText))) = LCase(baseText) Then
            RelativeTo = Mid(fullText, Len(baseText) + 1)
         Else
            RelativeTo = ""
         End If
      End Function

      ' Case-insensitive wildcard match supporting "*" and "?".
      Shared Function MatchesPattern(pName As String, pPattern As String) As Boolean
         Dim pattern As String = Trim(pPattern)
         If (pattern = "") Or (pattern = "*") Or (pattern = "*.*") Then
            MatchesPattern = True
            Exit Function
         End If
         Dim nameText As String = LCase(pName)
         Dim patText As String = LCase(pattern)
         Dim n As Integer = Len(nameText)
         Dim m As Integer = Len(patText)
         Dim i As Integer = 1
         Dim j As Integer = 1
         Dim starAt As Integer = 0
         Dim matchAt As Integer = 0
         Dim pc As String = ""
         While i <= n
            If j <= m Then
               pc = Mid(patText, j, 1)
            Else
               pc = ""
            End If
            If (pc = "?") Or ((pc <> "") And (pc <> "*") And (pc = Mid(nameText, i, 1))) Then
               i = i + 1
               j = j + 1
            ElseIf pc = "*" Then
               starAt = j
               matchAt = i
               j = j + 1
            ElseIf starAt > 0 Then
               j = starAt + 1
               matchAt = matchAt + 1
               i = matchAt
            Else
               MatchesPattern = False
               Exit Function
            End If
         End While
         While (j <= m) And (Mid(patText, j, 1) = "*")
            j = j + 1
         End While
         MatchesPattern = (j > m)
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
