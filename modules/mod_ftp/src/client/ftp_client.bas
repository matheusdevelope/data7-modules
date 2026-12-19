Imports mod_tobject
Imports ftp_connection_config
Imports ftp_engine
Imports ftp_engine_capabilities
Imports ftp_item
Imports ftp_item_list
Imports ftp_list_options
Imports ftp_transfer_options
Imports ftp_transfer_result
Imports ftp_transfer_report
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_local_file_system
Imports ftp_win32_local_file_system
Imports ftp_session
Imports ftp_listing_service
Imports ftp_directory_service
Imports ftp_file_service
Imports ftp_transfer_service
Imports ftp_verify_service
Imports ftp_folder_transfer_service

Namespace ftp_client

   ' Public facade. Owns the config, the engine and the local file system passed to the constructor.
   ' The engine is injected by the composition root: New FtpClient(cfg, New FtpWinInetEngine()).
   Class FtpClient
      Inherits TTObject

      Private _config As FtpConnectionConfig
      Private _localFs As FtpLocalFileSystem
      Private _session As FtpSession
      Private _listing As FtpListingService
      Private _directories As FtpDirectoryService
      Private _files As FtpFileService
      Private _transfers As FtpTransferService
      Private _verifier As FtpVerifyService
      Private _folders As FtpFolderTransferService

      Sub New(pConfig As FtpConnectionConfig, pEngine As FtpEngine)
         MyBase.New()
         me.Compose(pConfig, pEngine, New FtpWin32LocalFileSystem())
      End Sub

      Sub New(pConfig As FtpConnectionConfig, pEngine As FtpEngine, pLocalFs As FtpLocalFileSystem)
         MyBase.New()
         me.Compose(pConfig, pEngine, pLocalFs)
      End Sub

      Private Sub Compose(pConfig As FtpConnectionConfig, pEngine As FtpEngine, pLocalFs As FtpLocalFileSystem)
         me._config = pConfig
         me._localFs = pLocalFs
         me._session = New FtpSession(pConfig, pEngine, True)
         me._listing = New FtpListingService(me._session)
         me._directories = New FtpDirectoryService(me._session, me._listing)
         me._files = New FtpFileService(me._session, me._listing)
         me._transfers = New FtpTransferService(me._session, me._listing, me._directories, pLocalFs)
         me._verifier = New FtpVerifyService(me._session, me._listing, me._files, pLocalFs)
         me._folders = New FtpFolderTransferService(me._session, me._listing, me._directories, me._transfers, pLocalFs)
      End Sub

      ' ---- composition accessors (not owned by the caller) -------------------------------

      Function Config() As FtpConnectionConfig
         Config = me._config
      End Function

      Function Session() As FtpSession
         Session = me._session
      End Function

      Function Listing() As FtpListingService
         Listing = me._listing
      End Function

      Function Directories() As FtpDirectoryService
         Directories = me._directories
      End Function

      Function Files() As FtpFileService
         Files = me._files
      End Function

      Function Transfers() As FtpTransferService
         Transfers = me._transfers
      End Function

      Function Verifier() As FtpVerifyService
         Verifier = me._verifier
      End Function

      Function Folders() As FtpFolderTransferService
         Folders = me._folders
      End Function

      Function Capabilities() As FtpEngineCapabilities
         Capabilities = me._session.Capabilities()
      End Function

      Function EngineName() As String
         EngineName = me._session.EngineName()
      End Function

      ' ---- connection --------------------------------------------------------------------

      Sub Connect()
         me._session.Connect()
      End Sub

      Sub Disconnect()
         me._session.Disconnect()
      End Sub

      Function IsConnected() As Boolean
         IsConnected = me._session.IsConnected()
      End Function

      ' ---- directories -------------------------------------------------------------------

      Function CurrentDirectory() As String
         CurrentDirectory = me._directories.CurrentDirectory()
      End Function

      Sub ChangeDirectory(pPath As String)
         me._directories.ChangeDirectory(pPath)
      End Sub

      ' Creates the directory and any missing parents; returns how many were created.
      Function MakeDirectory(pPath As String) As Integer
         MakeDirectory = me._directories.MakeDirectories(pPath)
      End Function

      ' pRecursive = True removes the whole tree.
      Sub RemoveDirectory(pPath As String, pRecursive As Boolean = False)
         If pRecursive Then
            me._directories.RemoveTree(pPath)
         Else
            me._directories.RemoveDirectory(pPath)
         End If
      End Sub

      Function DirectoryExists(pPath As String) As Boolean
         DirectoryExists = me._directories.Exists(pPath)
      End Function

      ' ---- files -------------------------------------------------------------------------

      Function FileExists(pPath As String) As Boolean
         FileExists = me._files.Exists(pPath)
      End Function

      ' Clone of the remote item or Null. Owned by the caller.
      Function Find(pPath As String) As FtpItem
         Find = me._files.Find(pPath)
      End Function

      Sub DeleteFile(pPath As String)
         me._files.DeleteFile(pPath)
      End Sub

      Sub Rename(pFromPath As String, pToPath As String)
         me._files.Rename(pFromPath, pToPath)
      End Sub

      Function FileSize(pPath As String) As Int64
         FileSize = me._files.FileSize(pPath)
      End Function

      ' ---- listing (lists are owned by the caller) ---------------------------------------

      Function ListDirectory(pPath As String, pPattern As String = "*") As FtpItemList
         ListDirectory = me._listing.ListDirectory(pPath, pPattern)
      End Function

      ' pOptions may be Null (non-recursive, everything).
      Function Search(pPath As String, pOptions As FtpListOptions) As FtpItemList
         Search = me._listing.Search(pPath, pOptions)
      End Function

      ' ---- transfers (results and reports are owned by the caller; pOptions may be Null) --

      Function Upload(pLocalPath As String, pRemotePath As String, pOptions As FtpTransferOptions) As FtpTransferResult
         Upload = me._transfers.Upload(pLocalPath, pRemotePath, pOptions)
      End Function

      Function Download(pRemotePath As String, pLocalPath As String, pOptions As FtpTransferOptions) As FtpTransferResult
         Download = me._transfers.Download(pRemotePath, pLocalPath, pOptions)
      End Function

      ' ---- integrity check (no hash, no download) ------------------------------------------

      ' Compares the sizes and a few byte windows of the remote file with the local file (see FtpVerifyOptions).
      ' pOptions may be Null (8 windows of 64 KB). The result is owned by the caller.
      Function Verify(pLocalPath As String, pRemotePath As String, pOptions As FtpVerifyOptions) As FtpVerifyResult
         Verify = me._verifier.Verify(pLocalPath, pRemotePath, pOptions)
      End Function

      Function UploadFolder(pLocalRoot As String, pRemoteRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport
         UploadFolder = me._folders.UploadFolder(pLocalRoot, pRemoteRoot, pOptions, pPattern, pRecursive)
      End Function

      Function DownloadFolder(pRemoteRoot As String, pLocalRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport
         DownloadFolder = me._folders.DownloadFolder(pRemoteRoot, pLocalRoot, pOptions, pPattern, pRecursive)
      End Function

      Overrides Sub Dispose()
         If Assigned(me._folders) Then
            me._folders.Free()
            me._folders = Null
         End If
         If Assigned(me._verifier) Then
            me._verifier.Free()
            me._verifier = Null
         End If
         If Assigned(me._transfers) Then
            me._transfers.Free()
            me._transfers = Null
         End If
         If Assigned(me._files) Then
            me._files.Free()
            me._files = Null
         End If
         If Assigned(me._directories) Then
            me._directories.Free()
            me._directories = Null
         End If
         If Assigned(me._listing) Then
            me._listing.Free()
            me._listing = Null
         End If
         If Assigned(me._session) Then
            me._session.Free()
            me._session = Null
         End If
         If Assigned(me._localFs) Then
            me._localFs.Free()
            me._localFs = Null
         End If
         If Assigned(me._config) Then
            me._config.Free()
            me._config = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
