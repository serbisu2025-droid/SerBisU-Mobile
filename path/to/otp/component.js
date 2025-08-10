import React, { useState } from 'react';

const OTPVerification = ({ onVerify }) => {
    const [otp, setOtp] = useState('');

    const handleSubmit = async (e) => {
        e.preventDefault();
        // Logic to verify the OTP
        const response = await verifyOTP(otp); // Assuming verifyOTP is a function that verifies the OTP
        if (response.success) {
            onVerify(); // Proceed to the next step
        } else {
            alert('Invalid OTP, please try again.');
        }
    };

    return (
        <form onSubmit={handleSubmit}>
            <input
                type="text"
                value={otp}
                onChange={(e) => setOtp(e.target.value)}
                placeholder="Enter 6-digit OTP"
                maxLength="6"
                required
            />
            <button type="submit">Verify OTP</button>
        </form>
    );
};

export default OTPVerification; 