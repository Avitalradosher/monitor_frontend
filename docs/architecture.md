# ארכיטקטורת הפרונט · Heart Monitor

אפליקציית Flutter מנהלת את ההכנה ואת מסלול המחקר במכשיר. מדידות דופק נשלחות לשרת Flask לעיבוד, והתקדמות המשתתף נשמרת דרך ממשק נתוני המחקר.

```mermaid
flowchart TD
    App["main.dart → shell/app.dart · אתחול, שפה וניווט"]
    App --> Settings["הגדרות · כניסת מנהל"]
    Settings --> Activation["ExperimentApi → POST /data/research-admin/activate"]
    Activation --> Admin["ResearchAdminMode · שמירה במכשיר עד יציאה"]
    Admin -->|"מעקף הכנה"| Prep
    Admin -->|"פתיחת שלבים ובחירת אימון"| Home
    App --> Forms["שאלוני מחקר · טיוטה והגשה"]
    Forms --> FormsApi["Flask /data/research-questionnaires → Azure SQL"]
    Forms -->|"הגשת פתיחה"| Prep
    App --> Prep["prep/ + calibration/ · הכנה ותרגול"]
    App --> Home["ForestTrailHome · שלבי המחקר והניווט"]
    Home --> Map["TrailMap · ציור, גלילה ואינטראקציה"]
    Home --> Study["הערכות PRE/POST או אימון PPG/שמע"]
    Home -->|"אחרי הערכת שלב 10"| Forms
    Home --> Store["ExperimentStore · מטמון והתמדה"]
    Study -->|"ציון ומדידות תקינות בסיום שלב"| Store
    Store --> Data["ExperimentApi → Flask /data/*"]

    Prep --> Capture["HeartbeatRecordingScreen · מצלמה, תזמון ותיאום"]
    Study -->|"הערכות ואימון PPG"| Capture
    Capture --> Guide["recording_guide_widgets.dart · הנחיות, תצוגה ועיבוד"]
    Capture --> Upload["process_video_client.dart → Flask /process_video"]
    Capture -->|"תוצאה למסלול שקרא להקלטה"| Result["כיול, אימון והערכה"]
    Result --> Quality["recording_quality.dart · פענוח איכות המדידה"]
    Quality --> Feedback["משוב לפי כללי הכיול, האימון או ההערכה"]
```

- **מסלול היער** — `ForestTrailHome` טוען ושומר התקדמות ומפעיל את השלבים. `TrailMap` מקבל את נתוני המסלול ואת פעולות המשתמש דרך הממשק הקיים.
- **הקלטה משותפת** — מסך ההקלטה מחזיק את המצלמה, מנהל טיימרים ומעביר נתוני תצוגה לרכיבי ההנחיה, ההקלטה והעיבוד.
- **איכות המדידה** — `not_reading` מקבל עדיפות על תווית האיכות. הכיול דורש `good` מפורש. האימון וההערכה דוחים `bad` ו־`not_reading`.

מצב מנהל עוקף את חובת ההכנה ואת נעילת השלבים. ההפעלה מסמנת בשרת את רשומת המשתתף, והטוגל המקומי בוחר את מסך האימון. לאחר יציאה חוזרים לפעול לפי קבוצת השרת ולפי מגבלות המסלול הרגיל.
