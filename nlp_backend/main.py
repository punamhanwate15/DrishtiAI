
from fastapi import FastAPI
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from sentence_transformers import SentenceTransformer, util

app = FastAPI(title="Drishti AI Voice Assistant")

# --------------------------------
# LOAD MULTILINGUAL NLP MODEL
# --------------------------------

MODEL_NAME = "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2"

print("Loading Drishti AI multilingual NLP model...")

model = SentenceTransformer(MODEL_NAME)

# --------------------------------
# DRISHTI AI FEATURE INTENTS
# --------------------------------

INTENTS = {
    "open_camera": [
        "Open the camera.",
        "Start camera.",
        "कॅमेरा सुरू करा.",
        "कॅमेरा उघडा."
    ],

    "object_detection": [
        "Describe objects and surroundings in front of me.",
        "Tell me what is in front of me.",
        "What objects can you see around me?",
        "माझ्या समोर असलेल्या वस्तू आणि परिसराची माहिती द्या.",
        "माझ्यासमोर काय आहे ते सांगा.",
        "समोर कोणत्या वस्तू आहेत ते ओळखा."
    ],

    "currency_scan": [
        "Identify Indian currency notes.",
        "Tell me the value of this banknote.",
        "Recognize money and currency.",
        "भारतीय नोट ओळखा.",
        "या नोटची किंमत सांगा.",
        "पैसे ओळखून त्यांची किंमत सांगा."
    ],

    "read_text": [
        "Read the text in front of me.",
        "Read this document aloud.",
        "Recognize written text.",
        "समोरचा मजकूर वाचून दाखवा.",
        "हे लिहिलेले वाचून ऐकवा.",
        "मजकूर ओळखा."
    ],

    "read_history": [
        "Show my previous scan results.",
        "Open my history.",
        "I want to hear my previous results.",
        "माझे जुने स्कॅन दाखवा.",
        "माझे आधीचे परिणाम ऐकायचे आहेत.",
        "माझा इतिहास दाखवा."
    ],

    "open_settings": [
        "Open application settings.",
        "I want to change settings.",
        "Change my app preferences.",
        "मला सेटिंग बदलायच्या आहेत.",
        "सेटिंग उघडा."
    ],

    "total_amount": [
        "Calculate my total recognized currency amount.",
        "What is the total amount?",
        "Tell me the total money value.",
        "एकूण रक्कम किती झाली?",
        "माझे एकूण पैसे किती आहेत?"
    ],

    "help": [
        "Explain all available application features.",
        "What can this application do?",
        "How can I use this app?",
        "या अॅपमध्ये काय करता येते?",
        "मला मदत करा.",
        "ही अॅप कशी वापरायची?"
    ],

    "stop_listening": [
        "Stop listening.",
        "Stop voice recognition.",
        "आवाज ऐकणे बंद करा.",
        "ऐकणे थांबवा."
    ],

    "resume_listening": [
        "Start listening again.",
        "Resume voice recognition.",
        "पुन्हा ऐकायला सुरुवात करा.",
        "ऐकणे पुन्हा सुरू करा."
    ],

    "go_home": [
        "Go to home screen.",
        "Return to home page.",
        "मुख्य स्क्रीनवर जा.",
        "होम स्क्रीन उघडा."
    ]
}

# --------------------------------
# PREPARE INTENT EMBEDDINGS
# --------------------------------

intent_labels = []
intent_descriptions = []

for intent, descriptions in INTENTS.items():
    for description in descriptions:
        intent_labels.append(intent)
        intent_descriptions.append(description)

intent_embeddings = model.encode(
    intent_descriptions,
    convert_to_tensor=True,
    normalize_embeddings=True
)

print("Drishti AI multilingual NLP model ready!")


# --------------------------------
# REQUEST MODEL
# --------------------------------

class VoiceRequest(BaseModel):
    message: str
    language: str = "mr"


# --------------------------------
# SEMANTIC INTENT UNDERSTANDING
# --------------------------------

def understand_message(message):

    if not message or not message.strip():
        return {
            "intent": "general_question",
            "confidence": 0.0,
            "needs_confirmation": True
        }

    user_embedding = model.encode(
        message.strip(),
        convert_to_tensor=True,
        normalize_embeddings=True
    )

    scores = util.cos_sim(
        user_embedding,
        intent_embeddings
    )[0]

    intent_scores = {}

    for index, score in enumerate(scores):

        intent = intent_labels[index]
        value = float(score)

        if (
            intent not in intent_scores
            or value > intent_scores[intent]
        ):
            intent_scores[intent] = value

    ranked = sorted(
        intent_scores.items(),
        key=lambda item: item[1],
        reverse=True
    )

    best_intent, best_score = ranked[0]

    # Confidence threshold
    if best_score < 0.50:
        return {
            "intent": "general_question",
            "confidence": round(best_score, 3),
            "needs_confirmation": True
        }

    return {
        "intent": best_intent,
        "confidence": round(best_score, 3),
        "needs_confirmation": False
    }


# --------------------------------
# HOME ENDPOINT
# --------------------------------

@app.post("/chat")
def chat(request: VoiceRequest):

    result = understand_message(request.message)

    replies = {
        "mr": "तुमची विनंती समजून घेतली आहे.",
        "en": "I have understood your request.",
        "hi": "मैंने आपकी बात समझ ली है।"
    }

    reply = replies.get(request.language, replies["en"])

    return JSONResponse(
        content={
            "intent": result["intent"],
            "confidence": result["confidence"],
            "needs_confirmation": result["needs_confirmation"],
            "language": request.language,
            "reply": reply
        },
        media_type="application/json; charset=utf-8"
    )


print("Drishti AI NLP backend initialized.")