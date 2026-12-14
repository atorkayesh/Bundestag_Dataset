@echo off
rem Scoped re-clean for the glued-column-marker fix (commit 10f2f9e).
rem Only the 1,150 sessions in outputs/diagnostics/colorder_sessions.txt are
rem redone; b_01 and b_02 skip every session whose output still exists.
setlocal
set PROJ=C:\Users\adama\Sciebo\Adama-Ali\Germany ^& Politics\bundestag-project
set LOG=%PROJ%\outputs\diagnostics\refit_colorder.log
set PYTHONIOENCODING=utf-8
set PYTHONUTF8=1
cd /d "%PROJ%"

echo === invalidate the 1,150 affected sessions === > "%LOG%"
python scripts\invalidate_sessions.py outputs\diagnostics\colorder_sessions.txt --apply >> "%LOG%" 2>&1
echo INVALIDATE_EXIT=%ERRORLEVEL% >> "%LOG%"

echo === b_01 (re-cleans only the invalidated sessions) === >> "%LOG%"
python src\b_01_text_cleaning.py >> "%LOG%" 2>&1
echo B01_EXIT=%ERRORLEVEL% >> "%LOG%"

echo === b_02 (re-attributes only those) === >> "%LOG%"
python src\b_02_speaker_identifier.py >> "%LOG%" 2>&1
echo B02_EXIT=%ERRORLEVEL% >> "%LOG%"

echo === e_01 === >> "%LOG%"
python src\e_01_gender.py >> "%LOG%" 2>&1
echo E01_EXIT=%ERRORLEVEL% >> "%LOG%"

echo === f_01 (full rebuild) === >> "%LOG%"
python src\f_01_build_dataset.py --preprocessed-dir "%PROJ%\data\preprocessed" --gender-csv "%PROJ%\data\outputs\gender_lookup.csv" --parties-csv "%PROJ%\docs\political-parties-past-75-years.csv" --excluded-speakers-csv "%PROJ%\docs\excluded_false_speakers.csv" --manual-gender-csv "%PROJ%\docs\manual_gender_overrides.csv" --name-corrections-csv "%PROJ%\docs\name_corrections.csv" --role-corrections-csv "%PROJ%\docs\role_corrections.csv" --location-party-csv "%PROJ%\docs\location_is_party.csv" --stammdaten "%PROJ%\docs\MdB-Stammdaten.xml" --output-dir "%PROJ%\bundestag_dataset_current" --version "v1.1-internal" >> "%LOG%" 2>&1
echo F01_EXIT=%ERRORLEVEL% >> "%LOG%"

echo === h_01 === >> "%LOG%"
python src\h_01_quality_audit.py --dataset-dir "%PROJ%\bundestag_dataset_current" --output-dir "%PROJ%\outputs" >> "%LOG%" 2>&1
echo H01_EXIT=%ERRORLEVEL% >> "%LOG%"
echo ALL_DONE >> "%LOG%"
