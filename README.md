# Wine4Windows

This project provides a framework from which Pyinstaller or cx_freeze can be used to compile a Python project into a Windows executable file/folder.

Since neither PyInstaller nor cx_freeze are cross-compilers, in order to build a Windows executable, pyinstaller/cx_freeze must be run on Windows. This project provides a Docker image `Wine4Windows` based on Ubuntu which uses WineHQ (and WineTricks) to create a Windows compatability layer. This layer enables us to build Windows executable files from a Linux machine.

Inside the Wine's virtual C drive (`drive_c`) MSVC Build tools are installed as well as python 3.12 and pip. WineTricks is used to install the dotnet 4.0 framework in Wine and Weston is used to provides a desktop for the image.

## References:

1. Wine: https://www.winehq.org/
2. WineTricks: https://github.com/Winetricks/winetricks
3. Weston: https://wayland.pages.freedesktop.org/weston/
4. PyInstaller: https://pyinstaller.org/en/stable/
5. cx_freeze: https://cx-freeze.readthedocs.io/en/stable/

### Dockerfile references for Wine, WineTricks, and VS Build Tools:

1. https://github.com/misyltoad/msvc-msbuild-wine-docker/tree/master

# How to Use:

## 1. Build Wine4Windows Docker Image (if not yet present)

From root directory `Dev/Wine4Windows` build the `wine4windows` image

```
>> docker build -t wine4windows .
```

## 2. Run Wine4Windows Container and Attach Shell

From the parent folder of the dev project's root directory (the dev project you wish to build an executable for), run the container, adding the dev project as a mounted volume.

From the command below, replace `yourDevProject` with the name of your dev project :

```
>> docker run -v /home/joanna/Dev/yourDevProject:/opt/msvc/pfx/drive_c/DevProject -e WINEPREFIX=/opt/msvc/pfx -e WINEDEBUG=-all --rm -it --entrypoint bash wine4windows
```

ex.
```
>> docker run -v /home/joanna/Dev/ExcelAnalysis:/opt/msvc/pfx/drive_c/DevProject -e WINEPREFIX=/opt/msvc/pfx -e WINEDEBUG=-all -e XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR --rm -it --entrypoint bash wine4windows
```

## Inside the Container:

## 2.1. Install the Project Dependecies in Wine

Install the project dependencies inside Wine (drive_c) inside the Wine4Windows container.

Presuming your pip reqirements are listed inside a file (stored in the project's root) named `requirements.txt,`, navigate to the `DevProject` folder and run the following to install the project dependencies: 

```
>> wine $WINEPREFIX/drive_c/Python/python.exe -m pip install -r requirements.txt
```

## 2.2. Build the Project in Wine

In order to generate a Windows exe, the project must be compiled on a Windows platform. To do so from a Linux machine, we use Wine.
Wine is a compatability layer capable for running Windows applications on Linux.

### Using PyInstaller:
requirements:
  - **yourDevProjectIcon.ico (optional)**: located at `yourDevProject/yourDevProjectIcon.ico`, the icon that will be used to represent your exe
	- **"Your Dev Project"**: name of the .exe file created
	- **mainPythonScript.py**: located at `yourDevProject/mainPythonScript.py`, the script you start to run your project

Navigate to the `DevProject` folder and run the following:

```
>> wine $WINEPREFIX/drive_c/Python/Scripts/pyinstaller.exe --onefile --windowed --icon=yourDevProjectIcon.ico --name "Your Dev Project" mainPythonScript.py
```

ex.:

```
>> wine $WINEPREFIX/drive_c/Python/Scripts/pyinstaller.exe --onefile --windowed --icon=annexH_Analyser.ico --name "Annex H Analyser" AnnexH_Analyser.py
```

### Using cx_freeze:
requirements:
 - **setup.py**: python file containing build instructions for cx-freeze

Presuming your build script is located in the in root directort of your project and named `setup.py`, navigate to the `DevProject` folder and run the following:

```
>> wine $WINEPREFIX/drive_c/Python/python.exe setup.py build
```

## 2.3. Close Shell, Destroy Container

```
>> exit
```

## Clean Up:

### Using PyInstaller:
Since the `dist` folder containing the executable was created in a Docker container through a shared volume, we need to return privledges to the user of the folder so that it can later be deleted

```
>> sudo chown -R $USER: dist
```
similarity for the `build` folder

```
>> sudo chown -R $USER: build
```

similarity for the .spec file

```
>> sudo chown -R $USER: 'Your Dev Project.spec'
```

### Using cx_freeze:
Since the `build` folder containing the executable was created in a Docker container through a shared volume, we need to return privledges to the user of the folder so that it can later be deleted

```
>> sudo chown -R $USER: build
```
