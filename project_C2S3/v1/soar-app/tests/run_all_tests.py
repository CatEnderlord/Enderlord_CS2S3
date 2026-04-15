#!/usr/bin/env python3
"""
Master Test Runner - Executes all test scripts and provides a comprehensive report.
"""

import subprocess
import sys
import os
from pathlib import Path
from datetime import datetime
import json

# Configure UTF-8 encoding for Windows console
if sys.stdout.encoding and 'utf' not in sys.stdout.encoding.lower():
    sys.stdout.reconfigure(encoding='utf-8')

# Define test scripts to run (in order)
TEST_SCRIPTS = [
    "quick_test.py",
    "test_blocking_ip.py",
    "test_listener.py",
    "test_rule_engine.py",
    "test_with_logging.py",
    "full_test.py",
    "final_test.py",
    "test_after_redeploy.py",
]

class TestRunner:
    def __init__(self):
        self.test_dir = Path(__file__).parent
        self.results = []
        self.start_time = datetime.now()
        
    def run_test(self, test_script):
        """Run a single test script and capture results."""
        test_path = self.test_dir / test_script
        
        if not test_path.exists():
            print(f"[SKIP] | {test_script} - File not found")
            self.results.append({
                "script": test_script,
                "status": "SKIPPED",
                "reason": "File not found",
                "duration": 0,
                "exit_code": None
            })
            return
        
        print(f"[RUN]   | {test_script}...", end=" ", flush=True)
        start = datetime.now()
        
        try:
            result = subprocess.run(
                [sys.executable, str(test_path)],
                cwd=str(self.test_dir),
                capture_output=True,
                text=True,
                encoding='utf-8',
                errors='replace',
                timeout=300  # 5 minute timeout per test
            )
            
            duration = (datetime.now() - start).total_seconds()
            
            if result.returncode == 0:
                status = "[PASS]"
                status_type = "PASSED"
            else:
                status = "[FAIL]"
                status_type = "FAILED"
            
            print(f"{status} ({duration:.2f}s)")
            
            stdout = result.stdout if result.stdout else ""
            stderr = result.stderr if result.stderr else ""
            
            self.results.append({
                "script": test_script,
                "status": status_type,
                "exit_code": result.returncode,
                "duration": duration,
                "stdout": stdout[-500:] if len(stdout) > 500 else stdout,
                "stderr": stderr[-500:] if len(stderr) > 500 else stderr,
            })
            
        except subprocess.TimeoutExpired:
            duration = (datetime.now() - start).total_seconds()
            print(f"[TIMEOUT] ({duration:.2f}s)")
            self.results.append({
                "script": test_script,
                "status": "TIMEOUT",
                "exit_code": None,
                "duration": duration,
                "reason": "Test exceeded 5 minute timeout"
            })
        except Exception as e:
            duration = (datetime.now() - start).total_seconds()
            print(f"[ERROR] ({duration:.2f}s)")
            self.results.append({
                "script": test_script,
                "status": "ERROR",
                "exit_code": None,
                "duration": duration,
                "error": str(e)
            })
    
    def print_summary(self):
        """Print a comprehensive summary of all test results."""
        total_duration = (datetime.now() - self.start_time).total_seconds()
        
        # Calculate statistics
        passed = sum(1 for r in self.results if r["status"] == "PASSED")
        failed = sum(1 for r in self.results if r["status"] == "FAILED")
        skipped = sum(1 for r in self.results if r["status"] == "SKIPPED")
        timeout = sum(1 for r in self.results if r["status"] == "TIMEOUT")
        errors = sum(1 for r in self.results if r["status"] == "ERROR")
        
        total = len(self.results)
        
        print("\n" + "="*70)
        print("TEST EXECUTION SUMMARY")
        print("="*70)
        print(f"Total Tests:      {total}")
        print(f"Passed:        {passed}")
        print(f"Failed:        {failed}")
        print(f"Timeout:       {timeout}")
        print(f"Errors:        {errors}")
        print(f"Skipped:       {skipped}")
        print(f"\nTotal Duration:   {total_duration:.2f}s")
        print("="*70)
        
        if failed > 0 or timeout > 0 or errors > 0:
            print("\n📋 DETAILED RESULTS FOR FAILURES/ERRORS:\n")
            for result in self.results:
                if result["status"] not in ["PASSED", "SKIPPED"]:
                    print(f"\n{result['script']} - {result['status']}")
                    print("-" * 70)
                    if "stderr" in result and result["stderr"]:
                        print("STDERR:")
                        print(result["stderr"])
                    if "stdout" in result and result["stdout"]:
                        print("STDOUT:")
                        print(result["stdout"])
                    if "reason" in result:
                        print(f"Reason: {result['reason']}")
                    if "error" in result:
                        print(f"Error: {result['error']}")
        
        # Return exit code (0 if all passed, 1 if any failed)
        return 0 if (failed == 0 and timeout == 0 and errors == 0) else 1
    
    def save_report(self):
        """Save detailed report to JSON file."""
        report = {
            "timestamp": self.start_time.isoformat(),
            "total_duration": (datetime.now() - self.start_time).total_seconds(),
            "summary": {
                "total": len(self.results),
                "passed": sum(1 for r in self.results if r["status"] == "PASSED"),
                "failed": sum(1 for r in self.results if r["status"] == "FAILED"),
                "skipped": sum(1 for r in self.results if r["status"] == "SKIPPED"),
                "timeout": sum(1 for r in self.results if r["status"] == "TIMEOUT"),
                "errors": sum(1 for r in self.results if r["status"] == "ERROR"),
            },
            "tests": self.results
        }
        
        report_path = self.test_dir / f"test_report_{self.start_time.strftime('%Y%m%d_%H%M%S')}.json"
        with open(report_path, 'w') as f:
            json.dump(report, f, indent=2)
        
        print(f"\n[REPORT] Saved: {report_path}")
    
    def run_all(self):
        """Run all tests."""
        print("[START] Test Execution Suite")
        print(f"[DIR] {self.test_dir}")
        print(f"[TIME] {self.start_time}")
        print("="*70 + "\n")
        
        for test_script in TEST_SCRIPTS:
            self.run_test(test_script)
        
        exit_code = self.print_summary()
        self.save_report()
        
        return exit_code


def main():
    runner = TestRunner()
    exit_code = runner.run_all()
    sys.exit(exit_code)


if __name__ == "__main__":
    main()
