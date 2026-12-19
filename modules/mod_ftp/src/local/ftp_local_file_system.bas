Imports Collections
Imports mod_tobject
Imports ftp_byte_stream

Namespace ftp_local_file_system

   ' Local disk abstraction used by transfers (injectable: Win32 in production, memory in tests).
   ' Paths use "\" separators. Implementations throw FtpException(LocalIoFailed) on I/O errors.
   MustInherit Class FtpLocalFileSystem
      Inherits TTObject

      Sub New()
         MyBase.New()
      End Sub

      Overridable Function FileExists(pPath As String) As Boolean
         Throw New Exception("FtpLocalFileSystem.FileExists must be implemented.")
      End Function

      Overridable Function DirectoryExists(pPath As String) As Boolean
         Throw New Exception("FtpLocalFileSystem.DirectoryExists must be implemented.")
      End Function

      ' Creates pPath and any missing parents.
      Overridable Sub EnsureDirectory(pPath As String)
         Throw New Exception("FtpLocalFileSystem.EnsureDirectory must be implemented.")
      End Sub

      ' No-op when the file does not exist.
      Overridable Sub DeleteFile(pPath As String)
         Throw New Exception("FtpLocalFileSystem.DeleteFile must be implemented.")
      End Sub

      Overridable Function FileSize(pPath As String) As Int64
         Throw New Exception("FtpLocalFileSystem.FileSize must be implemented.")
      End Function

      ' The caller frees the source (which closes it).
      Overridable Function OpenRead(pPath As String) As FtpByteSource
         Throw New Exception("FtpLocalFileSystem.OpenRead must be implemented.")
      End Function

      ' Creates or truncates the file. The caller frees the sink (which closes it).
      Overridable Function OpenWrite(pPath As String) As FtpByteSink
         Throw New Exception("FtpLocalFileSystem.OpenWrite must be implemented.")
      End Function

      ' Opens the file for reading positioned at byte pOffset (resume). The caller frees the source.
      Overridable Function OpenReadFrom(pPath As String, pOffset As Int64) As FtpByteSource
         Throw New Exception("FtpLocalFileSystem.OpenReadFrom must be implemented.")
      End Function

      ' Opens the file for appending (created when missing). The caller frees the sink.
      Overridable Function OpenAppend(pPath As String) As FtpByteSink
         Throw New Exception("FtpLocalFileSystem.OpenAppend must be implemented.")
      End Function

      ' Full paths of the files under pRoot. Owned by the caller.
      Overridable Function ListFiles(pRoot As String, pRecursive As Boolean) As StringList
         Throw New Exception("FtpLocalFileSystem.ListFiles must be implemented.")
      End Function

      ' Full paths of the directories under pRoot. Owned by the caller.
      Overridable Function ListDirectories(pRoot As String, pRecursive As Boolean) As StringList
         Throw New Exception("FtpLocalFileSystem.ListDirectories must be implemented.")
      End Function

      ' ---- path helpers ("\" separators) --------------------------------------------------

      Function NormalizePath(pPath As String) As String
         Dim text As String = Trim(pPath)
         Dim slash As String = "/"
         Dim back As String = "\"
         Dim result As String = ""
         Dim i As Integer
         Dim ch As String
         For i = 1 To Len(text)
            ch = Mid(text, i, 1)
            If ch = slash Then
               ch = back
            End If
            result = result & ch
         Next
         While (Len(result) > 3) And (Right(result, 1) = back)
            result = Left(result, Len(result) - 1)
         End While
         NormalizePath = result
      End Function

      Function Combine(pBase As String, pName As String) As String
         Dim baseText As String = me.NormalizePath(pBase)
         Dim nameText As String = me.NormalizePath(pName)
         While Left(nameText, 1) = "\"
            nameText = Mid(nameText, 2, Len(nameText))
         End While
         If baseText = "" Then
            Combine = nameText
            Exit Function
         End If
         If nameText = "" Then
            Combine = baseText
            Exit Function
         End If
         If Right(baseText, 1) = "\" Then
            Combine = baseText & nameText
         Else
            Combine = baseText & "\" & nameText
         End If
      End Function

      ' Position of the last "\" (0 when absent).
      Function LastSeparator(pText As String) As Integer
         Dim i As Integer = Len(pText)
         While i > 0
            If Mid(pText, i, 1) = "\" Then
               LastSeparator = i
               Exit Function
            End If
            i = i - 1
         End While
         LastSeparator = 0
      End Function

      ' "C:\" for a drive child, "" when there is no parent.
      Function ParentOf(pPath As String) As String
         Dim text As String = me.NormalizePath(pPath)
         Dim idx As Integer = me.LastSeparator(text)
         If idx = 0 Then
            ParentOf = ""
         ElseIf (idx = 3) And (Mid(text, 2, 1) = ":") Then
            If Len(text) > 3 Then
               ParentOf = Left(text, 3)
            Else
               ParentOf = ""
            End If
         Else
            ParentOf = Left(text, idx - 1)
         End If
      End Function

      Function NameOf(pPath As String) As String
         Dim text As String = me.NormalizePath(pPath)
         Dim idx As Integer = me.LastSeparator(text)
         If idx = 0 Then
            NameOf = text
         Else
            NameOf = Mid(text, idx + 1, Len(text))
         End If
      End Function

      ' pFull relative to pRoot ("a\b.txt"); "" when pFull is not under pRoot.
      Function RelativePath(pRoot As String, pFull As String) As String
         Dim rootText As String = me.NormalizePath(pRoot)
         Dim fullText As String = me.NormalizePath(pFull)
         If Right(rootText, 1) <> "\" Then
            rootText = rootText & "\"
         End If
         If LCase(Left(fullText, Len(rootText))) = LCase(rootText) Then
            RelativePath = Mid(fullText, Len(rootText) + 1, Len(fullText))
         Else
            RelativePath = ""
         End If
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
