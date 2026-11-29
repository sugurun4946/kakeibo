# C++について学ぶ
## アプリ開発を通じて身に着けた知識
### 関数のオーバーロード
「オーバーロード」（Overloading） は、同一クラス内で同じ名前のメソッドまたは関数を、異なる引数の型や数で複数定義すること  
サンプルコード
```
#include <iostream>

// 1. 引数が int型 2つの関数
int add(int a, int b) {
    return a + b;
}

// 2. 引数が double型 2つの関数（オーバーロード）
double add(double a, double b) {
    return a + b;
}

// 3. 引数が int型 3つの関数（オーバーロード）
int add(int a, int b, int c) {
    return a + b + c;
}

int main() {
    std::cout << add(3, 5) << std::endl;         // 1番目が呼ばれる (出力: 8)
    std::cout << add(2.5, 3.1) << std::endl;     // 2番目が呼ばれる (出力: 5.6)
    std::cout << add(1, 2, 3) << std::endl;      // 3番目が呼ばれる (出力: 6)
    return 0;
}
```
### 関数のオーバーライド
親クラス（基底クラス）にある関数を、子クラス（派生クラス）で同じ名前・引数・戻り値のまま上書きして再定義すること  
サンプルコード
```
#include <iostream>
using namespace std;

// 親クラス
class Animal {
public:
    virtual void speak() {
        cout << "動物が鳴く" << endl;
    }
};

// 子クラス
class Dog : public Animal {
public:
    void speak() override {
        cout << "ワンワン" << endl;
    }
};

class Cat : public Animal {
public:
    void speak() override {
        cout << "ニャーニャー" << endl;
    }
};

int main() {
    Animal* animal1 = new Dog();
    Animal* animal2 = new Cat();

    animal1->speak();  // ワンワン
    animal2->speak();  // ニャーニャー

    delete animal1;
    delete animal2;

    return 0;
}
```

