import { GoogleGenAI, GenerateContentResponse } from "@google/genai";

const apiKey = process.env.API_KEY || ''; // Ensure API_KEY is set in your environment
let ai: GoogleGenAI | null = null;

if (apiKey) {
  ai = new GoogleGenAI({ apiKey });
}

export const generateCaption = async (topic: string): Promise<string> => {
  if (!ai) return "API Key missing. Please set API_KEY.";
  
  try {
    const response: GenerateContentResponse = await ai.models.generateContent({
      model: 'gemini-3-flash-preview',
      contents: `Write a short, trendy, and engaging social media caption for a post about: ${topic}. Include 2-3 relevant emojis. Keep it under 20 words.`,
    });
    return response.text?.trim() || "Could not generate caption.";
  } catch (error) {
    console.error("Gemini API Error:", error);
    return "Error generating caption.";
  }
};

export const askAssistant = async (question: string, context: string): Promise<string> => {
  if (!ai) return "API Key missing. Please set API_KEY.";

  try {
    const response: GenerateContentResponse = await ai.models.generateContent({
      model: 'gemini-3-flash-preview',
      contents: `
        You are 'Vasiti AI', a helpful campus assistant for the Vasiti social app.
        Context about current data: ${context}
        
        User Question: ${question}
        
        Answer nicely and concisely.
      `,
    });
    return response.text?.trim() || "I'm having trouble thinking right now.";
  } catch (error) {
    console.error("Gemini API Error:", error);
    return "Sorry, I couldn't reach the server.";
  }
};
