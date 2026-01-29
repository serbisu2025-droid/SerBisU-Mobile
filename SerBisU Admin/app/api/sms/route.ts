    import { NextResponse } from 'next/server';

const SEMAPHORE_API_KEY = "19d2c681c1cde2ba78bb39a8174e444a";

export async function POST(request: Request) {
    try {
        const { numbers, message } = await request.json();

        if (!numbers || !message) {
            return NextResponse.json({ error: 'Missing numbers or message' }, { status: 400 });
        }

        const response = await fetch("https://semaphore.co/api/v4/messages", {
            method: "POST",
            headers: {
                "Content-Type": "application/x-www-form-urlencoded"
            },
            body: new URLSearchParams({
                apikey: SEMAPHORE_API_KEY,
                number: numbers,
                message: message
            })
        });

        const result = await response.json();

        if (response.ok) {
            return NextResponse.json(result);
        } else {
            return NextResponse.json({ error: 'Failed to send SMS via Semaphore', details: result }, { status: response.status });
        }
    } catch (error) {
        console.error('API SMS Error:', error);
        return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
    }
}
