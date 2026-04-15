import boto3
import json

def send_alert():
    sns = boto3.client('sns', region_name='us-east-1')
    
    # 1. Create a quick topic for this manual email alert
    print("Creating SNS topic...")
    topic = sns.create_topic(Name='Manual-IP-Alerts')
    topic_arn = topic['TopicArn']
    
    # 2. Subscribe the email address
    print("Subscribing prodanalexia340@gmail.com to the topic...")
    sns.subscribe(
        TopicArn=topic_arn,
        Protocol='email',
        Endpoint='prodanalexia340@gmail.com'
    )
    
    print("\n[!] IMPORTANT: AWS has just sent a subscription confirmation email to prodanalexia340@gmail.com.")
    print("You MUST click the 'Confirm subscription' link in that email before you can actually receive the notification.\n")
    
    input("Press Enter AFTER you have clicked the confirmation link in your email...")

    # 3. Publish the notification
    message = '''Security Alert: Malicious IP Blocked automatically via SOAR.
    
Details:
- IP Address was blocked
- Action Taken: Added to AWS WAF / Security Group blocklist.
- Blocked at: Now
'''
    print("Sending the blocked IP notification email...")
    response = sns.publish(
        TopicArn=topic_arn,
        Subject=' SOAR Security Alert: IP Blocked',
        Message=message
    )
    
    print(f"✅ Success! Email notification sent. Message ID: {response['MessageId']}")

if __name__ == '__main__':
    send_alert()