# 🍅 TomatoCare — Tomato Leaf Disease Classification

**An intelligent mobile application for preliminary tomato leaf disease classification using Classical Machine Learning, Flutter, and FastAPI.**

---

## 📌 Table of Contents

- [Project Overview](#-project-overview)
- [Problem Statement](#-problem-statement)
- [Project Objectives](#-project-objectives)
- [Key Features](#-key-features)
- [System Architecture](#-system-architecture)
- [Technologies Used](#-technologies-used)
- [Machine Learning Pipeline](#-machine-learning-pipeline)
- [Dataset](#-dataset)
- [Model Training](#-model-training)
- [Prediction and Confidence Policy](#-prediction-and-confidence-policy)
- [Backend API](#-backend-api)
- [Flutter Application](#-flutter-application)
- [Project Structure](#-project-structure)
- [Installation and Setup](#-installation-and-setup)
- [Running the Project](#-running-the-project)
- [Evaluation and Results](#-evaluation-and-results)
- [Limitations](#-limitations)
- [Future Improvements](#-future-improvements)
- [Team](#-team)

---

## 🌱 Project Overview

TomatoCare (LeafScan) is a mobile-based application designed to help users perform preliminary classification of tomato leaf diseases using images.

The project combines:

- **Flutter** for the mobile application.
- **FastAPI** for backend development and API communication.
- **Classical Machine Learning** for image classification.
- **OpenCV and Scikit-learn** for image processing and model development.

Users can select or capture an image of a tomato leaf, submit it to the backend, and receive a classification result.

The system also incorporates prediction validation and confidence-based rejection to reduce unreliable predictions.

**Important:** TomatoCare is an educational decision-support prototype. It does not replace professional agricultural diagnosis or laboratory testing.

---

## 🎯 Problem Statement

Tomato plants are vulnerable to several diseases that can negatively affect crop quality and agricultural productivity.

Identifying diseases at an early stage can be challenging, particularly for users who do not have extensive agricultural knowledge.

TomatoCare aims to provide an accessible preliminary classification tool that analyzes tomato leaf images and presents potential disease categories.

---

## 🎯 Project Objectives

1. Develop a mobile application for tomato leaf image submission.
2. Apply classical image processing techniques to extract meaningful visual features.
3. Train a Machine Learning model to classify tomato leaf conditions.
4. Build a REST API to connect the ML model with the Flutter application.
5. Validate input images and handle invalid requests.
6. Reduce unreliable predictions through a confidence-based prediction policy.
7. Provide an understandable and accessible user experience.

---

## ✨ Key Features

- Tomato leaf image selection.
- Image input validation.
- Preliminary classification into 10 categories.
- Classical Machine Learning classification.
- Backend integration using REST APIs.
- Confidence-based prediction acceptance and rejection.
- Error handling for invalid or unsupported inputs.
- Mobile-friendly user interface.

---

## 🏗️ System Architecture

TomatoCare follows a client-server architecture with three main layers.

### 1. Mobile Application — Flutter

The Flutter application is the user-facing layer.

Responsibilities:

- Allow users to select or capture leaf images.
- Perform client-side input checks.
- Send images to the backend through HTTP requests.
- Receive prediction responses.
- Display classification results and relevant messages.
- Handle loading states and API errors.

### 2. Backend — FastAPI

The backend acts as the communication layer between the mobile application and the Machine Learning pipeline.

Responsibilities:

- Expose REST API endpoints.
- Receive uploaded images.
- Validate incoming image data.
- Preprocess and prepare images for inference.
- Load the trained model.
- Execute predictions.
- Apply the prediction acceptance policy.
- Return structured JSON responses.

### 3. Machine Learning Layer

The ML layer performs image analysis and classification.

Its workflow consists of:

1. Image preprocessing.
2. Handcrafted feature extraction.
3. Feature standardization.
4. Logistic Regression classification.
5. Prediction confidence evaluation.
6. Final prediction acceptance or rejection.

### Architecture Diagram

```mermaid
flowchart TD
    A[User] --> B[Flutter Mobile Application]
    B --> C[Image Selection and Validation]
    C --> D[HTTP Multipart Request]
    D --> E[FastAPI Backend]
    E --> F[Input Validation]
    F --> G[Image Preprocessing]
    G --> H[Handcrafted Feature Extraction]
    H --> I[StandardScaler]
    I --> J[Logistic Regression]
    J --> K[Prediction Policy]
    K --> L{Prediction Reliable?}
    L -->|Yes| M[Accepted Prediction]
    L -->|No| N[Rejected / Uncertain Result]
    M --> O[JSON Response]
    N --> O
    O --> B
    B --> P[Display Result]
```

---

## 🛠️ Technologies Used

### Mobile Development

| Technology | Purpose |
|---|---|
| Flutter | Cross-platform mobile development |
| Dart | Application programming language |
| HTTP | Backend communication |

### Backend Development

| Technology | Purpose |
|---|---|
| Python | Backend and ML programming |
| FastAPI | REST API framework |
| Uvicorn | ASGI server |
| Pydantic | Request and data validation |

### Machine Learning and Image Processing

| Technology | Purpose |
|---|---|
| NumPy | Numerical operations |
| Pandas | Dataset analysis |
| OpenCV | Image preprocessing |
| Scikit-image | Image feature extraction |
| Scikit-learn | Machine Learning |
| Joblib | Model serialization |
| Matplotlib | Visualization and evaluation |

---

## 🧠 Machine Learning Pipeline

TomatoCare uses **Classical Machine Learning**, not Deep Learning.

The classification system is based on handcrafted image features and Logistic Regression.

### 1. Image Preprocessing

Images are prepared before feature extraction.

The preprocessing workflow includes:

- Image resizing.
- Color space conversion.
- Contrast enhancement.
- Leaf region processing.
- Image normalization where required by the extraction pipeline.

### 2. Handcrafted Feature Extraction

Instead of using a pretrained neural network, the system extracts manually designed visual features.

The extracted features include:

| Feature | Description |
|---|---|
| Color Statistics | Describes color distribution in different color spaces |
| HSV Features | Represents hue, saturation, and value information |
| Lab Features | Captures color information using the Lab color space |
| CLAHE | Improves local image contrast |
| Leaf Mask | Helps isolate the leaf region |
| Lesion Ratios | Measures relevant damaged or discolored regions |
| Spatial Features | Captures the distribution of visual patterns |
| LBP | Local Binary Patterns for texture analysis |
| HOG | Histogram of Oriented Gradients |
| GLCM | Gray-Level Co-occurrence Matrix for texture relationships |
| Gradient Statistics | Describes image intensity changes |

The extracted features are combined into a numerical feature vector.

### 3. Feature Standardization

The extracted features are passed through StandardScaler.

StandardScaler transforms features to have approximately zero mean and unit variance based on the training data.

This helps prevent features with larger numerical ranges from dominating the learning process.

### 4. Classification Model

The final classifier is:

**Logistic Regression**

Configuration:

| Parameter | Value |
|---|---|
| Model | Logistic Regression |
| C | 0.1 |
| Class Weight | balanced |
| Max Iterations | 500 |
| Random State | 42 |
| Solver | lbfgs |

The model predicts probability scores for the available classes.

### 5. Model Serialization

The trained model is saved using Joblib.

The model bundle contains:

- Trained classifier.
- Class labels.
- Model configuration information.

The saved model is loaded by the backend during inference.

---

## 📊 Dataset

The project dataset contains tomato leaf images organized into 10 classes.

### Dataset Statistics

| Property | Value |
|---|---|
| Total Images | 18,146 |
| Number of Classes | 10 |
| Image Resolution | 256 × 256 |
| Image Format | JPEG |
| Color Format | RGB |
| Training Set | 12,702 |
| Validation Set | 2,719 |
| Test Set | 2,725 |

### Dataset Split

| Split | Percentage | Images |
|---|---:|---:|
| Training | ~70% | 12,702 |
| Validation | ~15% | 2,719 |
| Testing | ~15% | 2,725 |

### Classification Categories

The system supports the following classes:

1. Bacterial Spot
2. Early Blight
3. Healthy
4. Late Blight
5. Leaf Mold
6. Septoria Leaf Spot
7. Spider Mites (Two-Spotted Spider Mite)
8. Target Spot
9. Tomato Mosaic Virus
10. Tomato Yellow Leaf Curl Virus

### Dataset Quality Audit

The dataset was also examined for quality issues.

The audit identified:

- Class imbalance.
- An imbalance factor of approximately 14.36×.
- No detected corrupted images.
- No detected exact duplicates.
- 42 near-duplicate cross-split pairs requiring attention.

Class imbalance was considered during model development through the use of class weighting.

**Note:** The dataset is not included in the GitHub repository because of its size. Training requires obtaining the dataset separately and arranging it according to the expected directory structure.

---

## ⚙️ Model Training

The training workflow follows a controlled evaluation protocol.

1. Load the training and validation datasets.
2. Extract handcrafted features.
3. Fit feature standardization using training data only.
4. Train Logistic Regression using candidate regularization values.
5. Evaluate candidate models on validation data.
6. Select the best configuration.
7. Evaluate the selected model on the test set.

The validation search included:

```python
C_VALUES = [0.03, 0.1, 0.3, 1.0]
```

The test set is reserved for final evaluation rather than repeated hyperparameter selection.

---

## 🛡️ Prediction and Confidence Policy

A high classification probability alone does not guarantee that a prediction is reliable.

For this reason, TomatoCare uses an additional prediction policy.

The policy considers:

- Top-1 prediction probability.
- Difference between the highest and second-highest probabilities.
- Feature distance from the reference training distribution.

The system can accept a prediction or reject it when the input does not satisfy the reliability conditions.

### Current Policy Configuration

| Parameter | Value |
|---|---:|
| Minimum Top-1 Probability | 0.88997 |
| Minimum Prediction Margin | 0.79189 |
| Feature Distance Cutoff | 1.73920 |

The validation policy was developed using a development/holdout split of 50/50.

**Important:** These thresholds are project-specific validation settings, not universal medical or agricultural confidence guarantees.

---

## 🔌 Backend API

The backend is implemented using FastAPI.

### Main Endpoints

#### Health Check

```http
GET /health
```

Used to verify whether the backend and model are loaded correctly.

#### Image Prediction

```http
POST /predict
```

Accepts an uploaded image using multipart/form-data.

Request field:

```text
file: image file
```

The backend processes the image and returns the prediction result according to the API response schema.

### API Documentation

When the backend is running, FastAPI provides interactive documentation at:

```text
http://127.0.0.1:8000/docs
```

### Health Information

The health endpoint reports information such as:

- Model loading status.
- Number of supported classes.
- Input validation component status.
- Semantic leaf detection status.

Semantic leaf detection is not currently implemented as a separate capability.

---

## 📱 Flutter Application

The Flutter application provides the interface through which users interact with the system.

Its responsibilities include:

- Image selection.
- Image submission.
- Communication with the FastAPI backend.
- Processing API responses.
- Displaying results.
- Handling network and validation errors.

The application communicates with the backend using HTTP.

The default Android Emulator backend address is:

```text
http://10.0.2.2:8000
```

This address allows the Android Emulator to communicate with the development machine's localhost.

For a physical Android device, use the computer's local network IP address instead.

---

## 📁 Project Structure

The main repository is organized into three primary directories:

```text
LeafScan/
│
├── leaf_scan/
│   └── Flutter Mobile Application
│
├── TomatoCare_API/
│   ├── main.py
│   ├── .venv/
│   ├── requirements.txt
│   ├── Model Files
│   ├── Prediction Policy
│   └── Backend and ML Components
│
├── TomatoCare_Submission/
│   ├── Model/
│   ├── Training and Evaluation Scripts
│   ├── Dataset Audit Scripts
│   └── Documentation and Reports
│
├── .gitignore
└── README.md
```

### Important ML and Backend Files

| File | Responsibility |
|---|---|
| `train_tomatocare.py` | Model training and hyperparameter selection |
| `features.py` | Handcrafted feature extraction |
| `predict.py` | Prediction logic |
| `input_validation.py` | Input validation |
| `prediction_policy.json` | Prediction acceptance thresholds |
| `data_preprocessing.py` | Image and dataset preprocessing |
| `evaluate.py` | Model evaluation |
| `dataset_audit.py` | Dataset quality analysis |
| `main.py` | FastAPI application and endpoints |

The exact locations of individual training and evaluation scripts may differ between the API and submission directories.

---

## 🚀 Installation and Setup

### Prerequisites

Install the following:

- Python 3.12
- Flutter SDK
- Dart SDK
- Android Studio
- Android SDK
- Git

### 1. Clone the Repository

```bash
git clone https://github.com/MohamedAliRizk-11/LeafScan-TomatoCare.git
```

Navigate to the project directory:

```bash
cd LeafScan-TomatoCare
```

### 2. Setup the Backend

Navigate to the API directory:

```bash
cd TomatoCare_API
```

Create a virtual environment:

```bash
python -m venv .venv
```

Activate it on Windows:

```bash
.venv\Scripts\activate
```

Install dependencies:

```bash
python -m pip install --upgrade pip
pip install -r requirements.txt
```

Ensure the trained model and prediction policy files are available in their expected locations.

### 3. Setup the Flutter Application

Open another terminal and navigate to:

```bash
cd leaf_scan
```

Install Flutter dependencies:

```bash
flutter pub get
```

Check the Flutter environment:

```bash
flutter doctor
```

---

## ▶️ Running the Project

The mobile application and backend must run simultaneously during local development.

### Terminal 1 — Start FastAPI Backend

From the `TomatoCare_API` directory, activate the virtual environment:

```bash
.venv\Scripts\activate
```

Start the server:

```bash
python -m uvicorn main:app --host 0.0.0.0 --port 8000
```

The backend should now be available at:

```text
http://127.0.0.1:8000
```

Test the health endpoint:

```text
http://127.0.0.1:8000/health
```

Open the interactive API documentation:

```text
http://127.0.0.1:8000/docs
```

### Terminal 2 — Start Flutter Application

Navigate to the Flutter directory:

```bash
cd leaf_scan
```

Check available devices:

```bash
flutter devices
```

Run the application:

```bash
flutter run
```

### Important: Android Emulator Connection

For an Android Emulator, the backend address is:

```text
http://10.0.2.2:8000
```

Do not use `127.0.0.1` inside the Android Emulator to access the computer's backend.

### Important: Physical Android Device

If you are running the application on a physical phone:

1. Connect the phone and computer to the same Wi-Fi network.
2. Find your computer's local IPv4 address.
3. Use the computer's IP address with port `8000`.
4. Make sure Windows Firewall allows the backend connection.

Example:

```text
http://192.168.x.x:8000
```

Replace the example address with your actual local IP.

The Flutter application's configured API base URL must match the selected environment.

---

## 📈 Evaluation and Results

### Original Test Set Evaluation

The selected model achieved the following reported results:

| Metric | Result |
|---|---:|
| Test Accuracy | 95.67% |
| Macro F1-Score | 94.78% |

These results represent the original held-out test evaluation.

### Prediction Policy Validation

The validation holdout reported:

| Metric | Result |
|---|---:|
| Accepted Accuracy | 98.59% |
| Coverage | 88.68% |

### Batch Inference Test

A separate batch test was performed on 100 test images.

| Metric | Result |
|---|---:|
| Total Images | 100 |
| Accepted Predictions | 90 |
| Rejected Predictions | 10 |
| Accepted Accuracy | 98.89% |

The batch test included one incorrectly accepted prediction.

**Evaluation Note:** The original test accuracy, validation policy results, and batch accepted accuracy measure different evaluation settings. They should not be interpreted as directly interchangeable metrics.

---

## ⚠️ Limitations

TomatoCare has several limitations:

- It supports only the 10 classes included in the training dataset.
- Predictions depend on image quality and the similarity of input images to the training distribution.
- The system is not a professional agricultural diagnostic tool.
- The handcrafted feature pipeline may be sensitive to lighting, backgrounds, and image conditions.
- The prediction rejection policy reduces some unreliable outputs but cannot guarantee correctness.
- The dataset may not represent every real-world tomato-growing environment.
- Semantic leaf detection is not currently implemented as a separate feature.

---

## 🔮 Future Improvements

Potential future improvements include:

- Expanding the dataset with more real-world tomato leaf images.
- Improving robustness to different lighting and background conditions.
- Enhancing input validation.
- Improving the user experience and result explanations.
- Conducting additional external validation with agricultural experts.
- Improving deployment reliability and monitoring.
- Adding support for additional tomato disease categories.

---

## 👥 Team

**Project: TomatoCare / LeafScan**

Developed as an academic graduation project.

| Team Member | Contribution |
|---|---|
| Mohamed Ali Rizk | Flutter Mobile Development |
| Mohamed Elmasry | Flutter & UI/UX |
| Mohamed Nagah | Frontend Development |
| Mohamed Gomaa | Full-Stack Development |

---

## 📌 Disclaimer

TomatoCare is an educational prototype developed for preliminary tomato leaf disease classification using classical machine learning techniques.

Its predictions are intended for informational and educational purposes only and should not be considered a definitive agricultural diagnosis.

---

## 📄 License

This project is developed for academic and educational purposes. Licensing and dataset redistribution permissions should be reviewed before public commercial use.
