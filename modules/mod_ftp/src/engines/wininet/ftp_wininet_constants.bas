Imports mod_tobject

Namespace ftp_wininet_constants

   ' Win32 and WinINet constants used exclusively by the WinINet engine.
   Class FtpWinInetConstants
      Inherits TTObject

      Shared Function OpenTypePreconfig() As Long
         OpenTypePreconfig = 0
      End Function

      Shared Function OpenTypeDirect() As Long
         OpenTypeDirect = 1
      End Function

      Shared Function ServiceFtp() As Long
         ServiceFtp = 1
      End Function

      ' 0x08000000 (INTERNET_FLAG_PASSIVE).
      Shared Function FlagPassive() As Long
         FlagPassive = 134217728
      End Function

      ' 0x80000000 (INTERNET_FLAG_RELOAD) as signed 32-bit Long.
      Shared Function FlagReload() As Long
         FlagReload = -2147483647 - 1
      End Function

      ' 0x04000000 (INTERNET_FLAG_DONT_CACHE).
      Shared Function FlagDontCache() As Long
         FlagDontCache = 67108864
      End Function

      Shared Function TransferTypeAscii() As Long
         TransferTypeAscii = 1
      End Function

      Shared Function TransferTypeBinary() As Long
         TransferTypeBinary = 2
      End Function

      ' 0x80000000 (GENERIC_READ) as signed 32-bit Long.
      Shared Function GenericRead() As Long
         GenericRead = -2147483647 - 1
      End Function

      ' 0x40000000 (GENERIC_WRITE).
      Shared Function GenericWrite() As Long
         GenericWrite = 1073741824
      End Function

      Shared Function OptionConnectTimeout() As Long
         OptionConnectTimeout = 2
      End Function

      Shared Function OptionSendTimeout() As Long
         OptionSendTimeout = 5
      End Function

      Shared Function OptionReceiveTimeout() As Long
         OptionReceiveTimeout = 6
      End Function

      Shared Function FileAttributeDirectory() As Long
         FileAttributeDirectory = 16
      End Function

      ' WIN32_FIND_DATAA layout (320 bytes).
      Shared Function FindDataSize() As Long
         FindDataSize = 320
      End Function

      Shared Function OffsetAttributes() As Long
         OffsetAttributes = 0
      End Function

      Shared Function OffsetLastWriteTime() As Long
         OffsetLastWriteTime = 20
      End Function

      Shared Function OffsetFileSizeHigh() As Long
         OffsetFileSizeHigh = 28
      End Function

      Shared Function OffsetFileSizeLow() As Long
         OffsetFileSizeLow = 32
      End Function

      Shared Function OffsetFileName() As Long
         OffsetFileName = 44
      End Function

      Shared Function MaxPath() As Long
         MaxPath = 260
      End Function

      ' Win32 and WinINet error codes.
      Shared Function ErrorFileNotFound() As Long
         ErrorFileNotFound = 2
      End Function

      Shared Function ErrorPathNotFound() As Long
         ErrorPathNotFound = 3
      End Function

      Shared Function ErrorAccessDenied() As Long
         ErrorAccessDenied = 5
      End Function

      Shared Function ErrorNoMoreFiles() As Long
         ErrorNoMoreFiles = 18
      End Function

      Shared Function ErrorFileExists() As Long
         ErrorFileExists = 80
      End Function

      Shared Function ErrorAlreadyExists() As Long
         ErrorAlreadyExists = 183
      End Function

      Shared Function ErrorInternetTimeout() As Long
         ErrorInternetTimeout = 12002
      End Function

      Shared Function ErrorInternetExtendedError() As Long
         ErrorInternetExtendedError = 12003
      End Function

      Shared Function ErrorInternetNameNotResolved() As Long
         ErrorInternetNameNotResolved = 12007
      End Function

      Shared Function ErrorInternetIncorrectUserName() As Long
         ErrorInternetIncorrectUserName = 12013
      End Function

      Shared Function ErrorInternetIncorrectPassword() As Long
         ErrorInternetIncorrectPassword = 12014
      End Function

      Shared Function ErrorInternetLoginFailure() As Long
         ErrorInternetLoginFailure = 12015
      End Function

      Shared Function ErrorInternetOperationCancelled() As Long
         ErrorInternetOperationCancelled = 12017
      End Function

      Shared Function ErrorInternetCannotConnect() As Long
         ErrorInternetCannotConnect = 12029
      End Function

      Shared Function ErrorInternetConnectionAborted() As Long
         ErrorInternetConnectionAborted = 12030
      End Function

      Shared Function ErrorInternetConnectionReset() As Long
         ErrorInternetConnectionReset = 12031
      End Function

      Shared Function ErrorFtpTransferInProgress() As Long
         ErrorFtpTransferInProgress = 12110
      End Function

      Shared Function ErrorFtpDropped() As Long
         ErrorFtpDropped = 12111
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
