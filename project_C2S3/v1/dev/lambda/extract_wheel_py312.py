#!/usr/bin/env python3
import zipfile
import os
import glob

site_packages = r"c:\Users\costi\Desktop\Codes\Fonty's File\Fonty's Projects - Semester3\CaseStudy2\project_C2S3\v1\dev\lambda\layer\python\lib\python3.12\site-packages"

# Find the wheel file
wheels = glob.glob(os.path.join(site_packages, "psycopg2_binary-*.whl"))

if wheels:
    wheel_path = wheels[0]
    print(f"Found wheel: {wheel_path}")
    
    # Extract the wheel
    with zipfile.ZipFile(wheel_path, 'r') as zip_ref:
        zip_ref.extractall(site_packages)
    
    print("Wheel extracted successfully")
else:
    print("No wheel file found")
