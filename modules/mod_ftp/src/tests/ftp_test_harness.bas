Imports mod_tobject

Namespace ftp_test_harness

   ' Minimal assertion collector. Prints one line per failure and a summary.
   Class FtpTestHarness
      Inherits TTObject

      PassCount As Integer
      FailCount As Integer
      Private _section As String

      Sub New()
         MyBase.New()
         me.PassCount = 0
         me.FailCount = 0
         me._section = ""
      End Sub

      Sub Section(pName As String)
         me._section = pName
         print("== " & pName)
      End Sub

      Sub Check(pCondition As Boolean, pName As String)
         If pCondition Then
            me.PassCount = me.PassCount + 1
         Else
            me.FailCount = me.FailCount + 1
            print("   FAIL [" & me._section & "] " & pName)
         End If
      End Sub

      Sub Equal(pActual As String, pExpected As String, pName As String)
         If pActual = pExpected Then
            me.PassCount = me.PassCount + 1
         Else
            me.FailCount = me.FailCount + 1
            print("   FAIL [" & me._section & "] " & pName & " expected=<" & pExpected & "> actual=<" & pActual & ">")
         End If
      End Sub

      Sub Fail(pName As String, pDetail As String)
         me.FailCount = me.FailCount + 1
         print("   FAIL [" & me._section & "] " & pName & ": " & pDetail)
      End Sub

      Function Success() As Boolean
         Success = (me.FailCount = 0)
      End Function

      Function Summary() As String
         Summary = "passed=" & CStr(me.PassCount) & " failed=" & CStr(me.FailCount)
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
